component displayName="Galaxie" output="true" hint="Galaxie Blog's main cfc. Handles database and other system functions. Originally written by Raymond Camden" {

	// Load utils imediately.
	variables.utils = createObject("component", application.utilsComponentPath);
	// Roles
	variables.roles = structNew();
	// Instantiate the Render.cfc to render stuff. This may fail when initally installing the blog with Lucee
	try {
		RendererObj = createObject("component", application.rendererComponentPath);
		// Object to send mail
		UtilsObj = createObject("component", application.utilsComponentPath);
	} catch (any cfcatch) {
	}

	// //*****************************************************************************************
	// 	Version
	// //******************************************************************************************

	// Current blog version (This is hardcoded, for now...)
	version = "5.35";
	versionName = "5.35 (Snow Dog)";
	versionDate =  "December 2026";

	// Require version 9 or higher as we are using ORM
	majorVersion = listFirst(server.coldfusion.productversion);
	minorVersion = listGetAt(server.coldfusion.productversion,2,".,");
	cfversion = majorVersion & "." & minorVersion;
	if ((server.coldfusion.productname is "ColdFusion Server" and cfversion lte 9)) {
		variables.utils.throw("Blog must be run under ColdFusion 9 or higher.");
	}
	variables.isColdFusionMX8 = server.coldfusion.productname is "ColdFusion Server" and cfversion gte 8;

	// cfg file
	// 2026-11-22: config/galaxie.ini.cfm (it was blog.ini.cfm, next to this file in org/camden/blog).
	variables.cfgFile = application.blogIniPath;

	// used for rendering
	variables.renderMethods = structNew();

	// used for settings
	variables.instance = "";

	// Note: when adding a new element in the settings page, you must put it here if it is usign Raymond's logic in blog.cfc. If you don't , you will get a 'xx is not a valid property.' error thrown from the utils.cfc, the new property has not been added to this list.
	public Galaxie function init(string name="default" hint="Blog name, defaults to default in galaxie.ini.cfm", struct instanceData hint="Allows you to specify BlogCFC info at runtime.") output="false" hint="Initialize the blog engine" {
		var renderDir = "";
		var renderCFCs = "";
		var cfcName = "";
		var md = "";
		if (isDefined("arguments.instanceData")) {
			instance = duplicate(arguments.instanceData);
		} else {
			if (not listFindNoCase(structKeyList(getProfileSections(variables.cfgFile)),name)) {
				variables.utils.throw("#arguments.name# isn't registered as a valid blog.");
			}
			instance = structNew();
			instance.dsn = variables.utils.configParam(variables.cfgFile,arguments.name,"dsn");
			instance.username = variables.utils.configParam(variables.cfgFile,arguments.name,"username");
			instance.password = variables.utils.configParam(variables.cfgFile,arguments.name,"password");
			// The values from the Blog and BlogOption rows (2026-11-23): their own function, so each request can refresh them without making a new Galaxie.cfc.
			refreshInstanceData();
		}
		// Name the blog
		instance.name = arguments.name;
		// If FailTo is blank, use Admin email
		if (instance.failTo is "") {
			instance.failTo = instance.ownerEmail;
		}
		// The services split out of this component (2026-11-22). Made last, so they see the settings above. Pages reach them as
		// application.blog.posts, application.blog.comments and so on.
		// The events (2026-11-22, Hooks.cfc): first, so every service can announce.
		this.hooks = createObject("component", application.modelsComponentPath & ".services.Hooks").init(this);
		// Outgoing webhooks (2026-11-22): listen to every event, once per start of the blog.
		this.webhooks = createObject("component", application.modelsComponentPath & ".services.Webhooks").init();
		try {
			this.webhooks.ensureListening(this.hooks);
		} catch (any cfcatch) {
		}
		// The public API, v1 (2026-11-23): api/v1/index.cfm; its change log listens to the post events.
		this.publicApi = createObject("component", application.modelsComponentPath & ".services.PublicApi").init();
		try {
			this.publicApi.ensureListening(this.hooks);
		} catch (any cfcatch) {
		}
		// Plugins (2026-11-23): loaded by ensureListeners, which Application.cfc calls once application.blog is in place.
		this.plugins = createObject("component", application.modelsComponentPath & ".services.Plugins").init();
		// The rows plugins keep for themselves (2026-12-13, ActivityPub plan Stage 0): the PluginRecord table.
		this.pluginRecords = createObject("component", application.modelsComponentPath & ".services.PluginRecords").init();
		// Share buttons under posts (2026-11-23): models/services/Sharing.cfc.
		this.sharing = createObject("component", application.modelsComponentPath & ".services.Sharing").init();
		// Your profiles (2026-12-13): the blog's own accounts elsewhere, for the menu, the Follow pod, the footer, rel=me and sameAs.
		this.socialProfiles = createObject("component", application.modelsComponentPath & ".services.SocialProfiles").init();
		// Custom feeds (2026-12-14): RSS feeds of the posts with some categories or tags, at <blog>/feed/<name>.
		// 2026-12-14 (GA): when CustomFeeds.cfc can't be compiled or started, the rest of the blog still runs (everything that uses it
		// first checks that it's there), and the real reason (file and line) goes to galaxieBlogErrors.log.
		try {
			this.customFeeds = createObject("component", application.modelsComponentPath & ".services.CustomFeeds").init();
		} catch (any cfcatch) {
			structDelete(this, "customFeeds");
			local.customFeedsWhere = "";
			if (isArray(cfcatch.tagContext ?: "") and arrayLen(cfcatch.tagContext)) {
				local.customFeedsWhere = (cfcatch.tagContext[1].template ?: "") & " line " & (cfcatch.tagContext[1].line ?: "");
			}
			application.customFeedsStartError = cfcatch.message & " " & (cfcatch.detail ?: "") & " " & local.customFeedsWhere;
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Custom feeds could not start (the blog runs without them): " & application.customFeedsStartError);
		}
		this.posts = createObject("component", application.modelsComponentPath & ".services.Posts").init(this);
		this.comments = createObject("component", application.modelsComponentPath & ".services.Comments").init(this);
		this.categories = createObject("component", application.modelsComponentPath & ".services.Categories").init(this);
		this.tags = createObject("component", application.modelsComponentPath & ".services.Tags").init(this);
		this.pageCollections = createObject("component", application.modelsComponentPath & ".services.PageCollections").init(this);
		// The hero's saves for posts and Page Collections alike (2026-12-09): models/services/Heroes.cfc.
		this.heroes = createObject("component", application.modelsComponentPath & ".services.Heroes").init(this);
		this.media = createObject("component", application.modelsComponentPath & ".services.Media").init(this);
		// The blog asks Azure Maps for its readers, so the key stays on the server (2026-12-24): api/maps.cfm.
		this.mapRequests = createObject("component", application.modelsComponentPath & ".services.MapRequests").init();
		// Road trips that play in a post's hero (2026-12-25): models/services/Journeys.cfc.
		this.journeys = createObject("component", application.modelsComponentPath & ".services.Journeys").init(this);
		// The weather at a journey's stops, and the place search of a blog without an Azure Maps key (2026-12-26).
		this.weather = createObject("component", application.modelsComponentPath & ".services.Weather").init();
		this.placeSearch = createObject("component", application.modelsComponentPath & ".services.PlaceSearch").init();
		this.themes = createObject("component", application.modelsComponentPath & ".services.Themes").init(this);
		this.users = createObject("component", application.modelsComponentPath & ".services.Users").init(this);
		this.visitors = createObject("component", application.modelsComponentPath & ".services.Visitors").init(this);
		this.feeds = createObject("component", application.modelsComponentPath & ".services.Feeds").init(this);
		// Categories, tags, collections and the home page order for the API and approved requests (2026-12-10).
		this.organizing = createObject("component", application.modelsComponentPath & ".services.Organizing").init(this);
		// Approval requests (2026-12-10): changes asked for with an API token that wait for a person's yes.
		this.approvals = createObject("component", application.modelsComponentPath & ".services.Approvals").init(this);
		return this;
	}

	// //*****************************************************************************************
	// 	Check to see if ORM is loaded TODO
	// //******************************************************************************************

	public boolean function doOrmReload() output="false" hint="Since CF2021, there is an ORM related error that says 'org.hibernate.QueryException: could not resolve property: DisplayBlogName'. This error occurs daily for some odd reason, but is resolved when ORM is reloaded. Check the query to see if it throws an exception and reload ORM if the error occurs" {
		reloadOrm = false;
		try {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Theme.ThemeSettingRef.DisplayBlogName as DisplayBlogName
					)
					FROM
					Theme as Theme ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		} catch (any cfcatch) {
			reloadOrm = true;
		}
		return reloadOrm;
	}

	// //*****************************************************************************************
	// 	Helper functions
	// //******************************************************************************************

	public string function currentRequestUri() output="false" hint="The path of the page being viewed, ie /blog/index.cfm/privacy (2026-10-31). Adobe ColdFusion and Lucee give it through getPageContext().getRequest().getRequestURI(); BoxLang's page context has no getRequestURI, so there it is made from the CGI scope." {
		try {
			return getPageContext().getRequest().getRequestURI();
		} catch (any cfcatch) {
			return cgi.script_name & cgi.path_info;
		}
	}

	public string function getWebPath(any url=currentRequestUri() hint="Defaults to the current path_info. When viewing pages outside of the main site, we can pass in the root URL, for example from the database.") output="false" hint="Gets the absolute path to the current web folder. If your blog is at https://www.gregoryalexander.com/blog/ for example, this should return '/blog/'. There is another script that Dan wrote (see  https://blog.pengoworks.com/index.cfm/2008/5/8/Getting-the-URLweb-folder-path-in-ColdFusion) with the same name, however, that particular function does not provide a path if you just provide a simple URL (ie http://www.google.com). I need to return a blank string if the URL does not contain a forward slash." {
		// Replace the index.cfm, index2.cfm, etc (I often develop a new page by appending a 2 after 'index'). Note: we also want to remove the forward slash in the URL.
		cleanedUrl = replaceNoCase(arguments.url, "/index.cfm", "");
		cleanedUrl = replaceNoCase(cleanedUrl, "/index2.cfm", "");
		// Get the parts of the URL
		urlParts = reMatch(
			"^\w+://|[^\/:]+|[\w\W]*$",
			 cleanedUrl
			);
		// If the blog is installed in the root directory, the urlParts[3] will not be defined and it will raise an error.
		try {
			webPath = urlParts[3];
		} catch (any cfcatch) {
			// Return a blank string
			webPath = "";
		}
		// Return it
		return webPath;
	}

	// Determine the base path from the page that is being viewed.
	public string function getBaseUrlFromDatabase() output="no" hint="This returns the path of the blog from the database. This value was set into the Blog URL field by the blog owner during installation." {
		// Get the blog URL from the database and remove the index.cfm extension.
		baseUrl = reReplace(application.BlogDbObj.getBlogUrl(), "(.*)/.cfm", "\1");
		return baseUrl;
	}

	public string function getBaseUrlFromPage() output="no" hint="This returns the path of the blog by inspecting the page that the blog resides in." {
		baseUrl = reReplace(currentRequestUri(), "(.*)/.cfm", "\1");
		return baseUrl;
	}

	public string function getVersion() output="false" hint="Returns the version of the blog." {
		return variables.version;
	}

	public string function getVersionName() output="false" hint="Returns the version of the blog." {
		return variables.versionName;
	}

	public string function getVersionDate() output="false" hint="Returns the version of the blog." {
		return variables.versionDate;
	}

	public string function getVersionDateText() output="false" hint="The version's month and year in the page's language (December 2026, décembre 2026), for the footer." {
		var monthNumber = listFindNoCase("January,February,March,April,May,June,July,August,September,October,November,December", listFirst(getVersionDate(), " "));
		var yearNumber = val(listLast(getVersionDate(), " "));
		// Anything but a month and a year is shown as it is.
		if (not monthNumber or listLen(getVersionDate(), " ") neq 2 or yearNumber lt 2000) {
			return getVersionDate();
		}
		return formatPageMonthYear(createDate(yearNumber, monthNumber, 1));
	}

	public struct function getKendoLanguage(required string kendoFolder hint="The Kendo folder's address, with its last slash.") output="false" hint="Kendo's own files for the page's language, when that isn't English and the blog's Kendo folder has them (Kendo Professional does; the Kendo Core that comes with Galaxie doesn't): { culture: 'fr-FR', files: [addresses] }. getKendoTextScript() puts them to use, with Galaxie's own words over them." {
		var result = { "culture": "", "files": [] };
		var culture = "";
		var cultureFile = "";
		var messagesFile = "";
		if (listFirst(getPageLanguage(), "-") eq "en" or left(arguments.kendoFolder, 4) eq "http") {
			return result;
		}
		culture = getLanguage().getRegionCode(getPageLanguage());
		cultureFile = arguments.kendoFolder & "js/cultures/kendo.culture." & culture & ".min.js";
		messagesFile = arguments.kendoFolder & "js/messages/kendo.messages." & culture & ".min.js";
		if (fileExists(expandPath(cultureFile))) {
			result.culture = culture;
			arrayAppend(result.files, cultureFile);
		}
		if (fileExists(expandPath(messagesFile))) {
			arrayAppend(result.files, messagesFile);
		}
		return result;
	}

	// Get the server offset value. This is used when the server is not in the same time zone as the user.
	public function getOffsetTime(required numeric serverTimeZoneOffset, required date date) output="false" {
		// Add or subtract the date with the server time zone offset value.
		dateWithServerTimeOffset = dateAdd( "h", arguments.serverTimeZoneOffset, arguments.date );
		// Return it.
		return dateWithServerTimeOffset;
	}

	public function getScriptTypeString() output="false" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var scriptTypeString = "";
		// Set the type string
		if (application.deferScriptsAndCss) {
			// Defers the loading of the script and css using the deferjs library.
			scriptTypeString = "deferjs";
		} else {
			scriptTypeString = "text/javascript";
		}
		return scriptTypeString;
	}

	public boolean function developerCopyOn() output="false" hint="Whether error emails also go to Galaxie Blog's developer (2026-11-04): the owner's choice in Blog Options, off unless ticked. Read once and kept in application.galaxieDeveloperCopy; Blog Options clears it when saved." {
		if (not structKeyExists(application, "galaxieDeveloperCopy")) {
			try {
				application.galaxieDeveloperCopy = application.events.getSetting(0, "developerCopy", "0") eq "1";
			} catch (any cfcatch) {
				return false;
			}
		}
		return application.galaxieDeveloperCopy;
	}

	public any function getErrorDigest() output="false" hint="The nightly error summary (models/ErrorDigest.cfc, 2026-10-18), created on first use and kept in application.errorDigest." {
		if (not structKeyExists(application, "errorDigest")) {
			lock name="galaxieErrorDigestCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(application, "errorDigest")) {
					application.errorDigest = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.ErrorDigest" : "models.ErrorDigest");
				}
			}
		}
		return application.errorDigest;
	}

	public any function getSetup() output="false" hint="The Site Wizard's saves (models/Setup.cfc, 5.0), created on first use - kept here like getScenes, so a reinit picks up a changed Setup.cfc." {
		if (not structKeyExists(variables, "setupObj")) {
			lock name="galaxieSetupCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "setupObj")) {
					variables.setupObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Setup" : "models.Setup");
				}
			}
		}
		return variables.setupObj;
	}

	public any function getAdminHome() output="false" hint="The admin home's Up next suggestions (models/AdminHome.cfc, 5.0), created on first use - kept here like getSetup." {
		if (not structKeyExists(variables, "adminHomeObj")) {
			lock name="galaxieAdminHomeCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "adminHomeObj")) {
					variables.adminHomeObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.AdminHome" : "models.AdminHome");
				}
			}
		}
		return variables.adminHomeObj;
	}

	public any function getDocuments() output="false" hint="Documents (2026-12-17, models/services/Documents.cfc): files in folders and who can open them, created on first use like getAdminHome." {
		if (not structKeyExists(variables, "documentsObj")) {
			lock name="galaxieDocumentsCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "documentsObj")) {
					variables.documentsObj = createObject("component", application.modelsComponentPath & ".services.Documents").init();
				}
			}
		}
		return variables.documentsObj;
	}

	public any function getVisitorPaths() output="false" hint="Visitor paths (models/services/VisitorPaths.cfc, 2026-12-20), created on first use like getStatistics." {
		if (not structKeyExists(variables, "visitorPathsObj")) {
			lock name="galaxieVisitorPathsCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "visitorPathsObj")) {
					variables.visitorPathsObj = createObject("component", application.modelsComponentPath & ".services.VisitorPaths").init();
				}
			}
		}
		return variables.visitorPathsObj;
	}

	public any function getPlaceNames() output="false" hint="Looks up visitors' place names saved with a question mark again (models/services/PlaceNames.cfc, 2026-12-22), created on first use like getStatistics." {
		if (not structKeyExists(variables, "placeNamesObj")) {
			variables.placeNamesObj = createObject("component", application.modelsComponentPath & ".services.PlaceNames").init();
		}
		return variables.placeNamesObj;
	}

	public any function getLanguage() output="false" hint="The blog's words in each language and dates and numbers in each language's way (models/services/Language.cfc, 5.35 multi-language). Reads the lang/ files once, on first use; a reinit makes a new blog object and so reads them again." {
		var languageMade = "";
		if (not structKeyExists(variables, "languageObj")) {
			lock name="galaxieLanguageCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "languageObj")) {
					languageMade = createObject("component", application.modelsComponentPath & ".services.Language").init(expandPath(application.baseUrl & "/lang/") & "/");
					// The owner's own wording (Languages window, models/Wording.cfc), put in before any request can use the words.
					try {
						languageMade.setOverrides(getWording().load());
					} catch (any wordingError) {
					}
					variables.languageObj = languageMade;
				}
			}
		}
		return variables.languageObj;
	}

	public string function getMainLanguage() output="false" hint="The blog's main language as a BCP 47 tag: the Main one in the Languages window (BlogLanguage.IsMain), or the blog's locale when the owner hasn't saved any languages." {
		return getTranslations().getMain().code;
	}

	public string function getLocaleLanguage() output="false" hint="The language of the blog's locale (Blog.BlogLocale, a Java locale name such as en_US) as a BCP 47 tag (en-US). en-US when it is empty. Translations.cfc uses it as the main language when none is saved; everything else asks getMainLanguage()." {
		var blogLocale = trim(application.BlogDbObj.getBlogLocale() ?: "");
		if (not len(blogLocale) or not reFindNoCase("^[a-z]{2,3}([_-][a-z0-9]{2,8})*$", blogLocale)) {
			return "en-US";
		}
		return replace(blogLocale, "_", "-", "all");
	}

	public string function getPageLanguage() output="false" hint="The language of the page being made: the request's own (request.galaxieLanguage, set from the address once translated posts arrive), or the blog's main language." {
		if (structKeyExists(request, "galaxieLanguage") and len(request.galaxieLanguage)) {
			return request.galaxieLanguage;
		}
		return getMainLanguage();
	}

	public string function getLanguageLocale(string language = "" hint="A language code, or empty for the page's language.") output="false" hint="The locale a language's dates and numbers are written in: the one the owner gave it in the Languages window (fr_CA for fr), or the language itself." {
		var code = len(arguments.language) ? arguments.language : getPageLanguage();
		var saved = getTranslations().findLanguage(code, false);
		if (structIsEmpty(saved) or not reFindNoCase("^[a-z]{2,3}([_-][a-z0-9]{2,8})*$", saved.locale)) {
			return code;
		}
		return replace(saved.locale, "_", "-", "all");
	}

	public string function getPageDirection() output="false" hint="rtl or ltr, for the page's dir attribute." {
		return getLanguage().getDirection(getPageLanguage());
	}

	public any function getTranslations() output="false" hint="Translated posts and pages and the blog's languages (models/Translations.cfc, 5.35), created on first use." {
		if (not structKeyExists(variables, "translationsObj")) {
			lock name="galaxieTranslationsCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "translationsObj")) {
					variables.translationsObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Translations" : "models.Translations").init();
				}
			}
		}
		return variables.translationsObj;
	}

	public any function getWording() output="false" hint="The owner's own wording for the reader text and emails (models/Wording.cfc, 5.35), created on first use." {
		if (not structKeyExists(variables, "wordingObj")) {
			lock name="galaxieWordingCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "wordingObj")) {
					variables.wordingObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Wording" : "models.Wording").init();
				}
			}
		}
		return variables.wordingObj;
	}

	public boolean function languagesOn() output="false" hint="True when the blog offers readers a language besides its main one (Languages window). False on almost every blog, which then works exactly as before." {
		return getTranslations().isOn();
	}

	public boolean function hasExtraLanguages() output="false" hint="True when the blog has any language besides its main one, shown to readers or not. For the editor's translations, and for the lists that must leave a hidden language's posts out." {
		return getTranslations().hasExtra();
	}

	public boolean function postIsHidden(required any postId) output="false" hint="True for a post in a language that isn't shown to readers (Shown unchecked in the Languages window): released or not, no visitor, feed, search engine or network gets it." {
		var code = "";
		if (not getTranslations().hasHidden()) {
			return false;
		}
		code = getTranslations().getPostLanguage(val(arguments.postId));
		return len(code) gt 0 and structIsEmpty(getTranslations().findLanguage(code));
	}

	public string function shownLanguagesHql(string alias = "Post") output="false" hint="An HQL condition that leaves out the posts of languages not shown to readers. Empty, so nothing extra, on a blog without a hidden language." {
		var codes = "";
		var language = "";
		if (not getTranslations().hasHidden() or not reFind("^[A-Za-z]{1,30}$", arguments.alias)) {
			return "";
		}
		for (language in getTranslations().getLanguages()) {
			codes = listAppend(codes, "'" & reReplace(language.code, "[^A-Za-z0-9-]", "", "all") & "'");
		}
		return " AND (#arguments.alias#.Language IS NULL OR #arguments.alias#.Language = '' OR #arguments.alias#.Language IN (#codes#)) ";
	}

	public string function getPageLanguageCode() output="false" hint="The page's language as it is kept on a post: the code of a translation (fr), or empty on a page in the main language." {
		return request.galaxieLanguage ?: "";
	}

	public boolean function isEnglish(string language = "" hint="A language code, or empty for the page's language.") output="false" hint="Whether the language is English, whose dates and times are written as they always were." {
		return listFirst(len(arguments.language) ? arguments.language : getPageLanguage(), "-") eq "en";
	}

	public string function getAdminLanguage() output="false" hint="The language of the admin site and of the emails to the owner: the main language when it is a kind of English, otherwise English." {
		return isEnglish(getMainLanguage()) ? getMainLanguage() : "en";
	}

	public void function useLanguageOf(required string link hint="A page of this blog, eg. the one a visitor signed in from.") output="false" hint="Makes the rest of the request speak the language of a page (its /fr/ prefix or ?lang=fr), for the addresses that have no language of their own: coming back from Google, a download link. Does nothing for a page in the main language." {
		var code = "";
		var rest = arguments.link;
		var base = "";
		var asked = "";
		var language = {};
		if (len(getPageLanguageCode()) or not languagesOn()) {
			return;
		}
		for (base in [reReplace(instance.blogUrl, "/+$", ""), reReplaceNoCase(instance.blogUrl, "/index\.cfm/*$", "")]) {
			if (len(base) and left(rest, len(base)) eq base) {
				rest = mid(rest, len(base) + 1, len(rest));
			}
		}
		code = getTranslations().fromPath(reReplaceNoCase(listFirst(rest & "?", "?##"), "^/*index\.cfm", ""));
		if (not len(code) and reFind("[?&]lang=[A-Za-z0-9-]{2,20}(&|##|$)", rest)) {
			asked = reReplace(rest, "^.*[?&]lang=([A-Za-z0-9-]{2,20}).*$", "\1");
			language = getTranslations().findLanguage(asked);
			code = structIsEmpty(language) or language.isMain ? "" : language.code;
		}
		if (len(code)) {
			request.galaxieLanguage = code;
			request.galaxieLanguagePrefix = getTranslations().prefixFor(code);
		}
	}

	/* The language of someone's order, booking or sign-up (5.35). Their emails can be sent much later and by something else: Stripe's
	webhook, the reminders, the owner approving. So the language of the page they did it on is kept, when it isn't the main one, in
	the event settings of post 0 (lang.order.12 = fr). kind is order, booking or rsvp. */
	public void function rememberLanguage(required string kind, required numeric id) output="false" hint="Keeps the page's language for an order, a booking or a sign-up. Nothing is kept on a page in the main language." {
		if (len(getPageLanguageCode()) and arguments.id gt 0 and structKeyExists(application, "events")) {
			try {
				application.events.setSetting(0, "lang." & arguments.kind & "." & arguments.id, getPageLanguageCode());
			} catch (any cfcatch) {
				cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "The language of #arguments.kind# #arguments.id# wasn't kept: #cfcatch.message#");
			}
		}
	}

	public string function visitorLanguage(required string kind, required numeric id) output="false" hint="The language to write to someone in about their order, booking or sign-up: the page's, when they are on one in another language; otherwise the one they ordered or booked in; otherwise the main language." {
		var code = getPageLanguageCode();
		var language = {};
		if (not len(code) and languagesOn() and structKeyExists(application, "events")) {
			code = application.events.getSetting(0, "lang." & arguments.kind & "." & arguments.id, "");
			language = len(code) ? getTranslations().findLanguage(code) : {};
			// A language the owner has turned off since: the main one.
			code = structIsEmpty(language) or language.isMain ? "" : language.code;
		}
		return len(code) ? code : getMainLanguage();
	}

	public string function getVisitorLink(required string query hint="eg. manageBooking=abc", string language = "" hint="A language code, or empty for the page's language.") output="false" hint="A link to the home page with something for its scripts to open (?manageBooking=...), in the visitor's language. In the main language it is the address it always was." {
		var code = len(arguments.language) ? arguments.language : getPageLanguage();
		var home = "";
		if (languagesOn() and len(getTranslations().prefixFor(code))) {
			home = getHomeLink(code);
			return home & (find("?", home) ? "&" : "?") & arguments.query;
		}
		return application.blogHostUrl & "/?" & arguments.query;
	}

	public string function formatVisitorDate(required any value, required string englishMask hint="The dateFormat mask an English page uses, as it always did.", string style = "long", string language = "") output="false" hint="A date for a visitor: the mask in English, the language's own way otherwise." {
		if (not isDate(arguments.value)) {
			return "";
		}
		return isEnglish(arguments.language) ? dateFormat(arguments.value, arguments.englishMask) : formatPageDate(arguments.value, arguments.style, arguments.language);
	}

	public string function addLanguagePrefix(required string link, string language = "" hint="A language code, main for the main language, or empty for the page's language.", boolean hiddenToo = false hint="For a post's own address: it has its prefix before its language is shown, so it doesn't change when it is.") output="false" hint="Puts a language's prefix into one of the blog's own addresses: https://example.com/blog/2026/12/19/a becomes https://example.com/blog/fr/2026/12/19/a. The main language and addresses outside the blog are left as they are." {
		var prefix = "";
		var base = "";
		if (not len(arguments.language)) {
			arguments.language = getPageLanguageCode();
		}
		if (not len(arguments.language) or arguments.language eq "main" or not (arguments.hiddenToo ? hasExtraLanguages() : languagesOn())) {
			return arguments.link;
		}
		prefix = getTranslations().prefixFor(arguments.language);
		if (not len(prefix)) {
			return arguments.link;
		}
		for (base in [instance.blogUrl, makeRewriteRuleSafeLink(instance.blogUrl)]) {
			base = reReplace(base, "/+$", "");
			if (left(arguments.link, len(base)) eq base and (len(arguments.link) eq len(base) or listFind("/,?,##", mid(arguments.link, len(base) + 1, 1)))) {
				return base & prefix & (len(arguments.link) eq len(base) ? "/" : (mid(arguments.link, len(base) + 1, 1) eq "/" ? "" : "/") & mid(arguments.link, len(base) + 1, len(arguments.link)));
			}
		}
		return arguments.link;
	}

	public array function getAlternateLinks(numeric postId = 0 hint="The post or page shown; 0 for the home page.") output="false" hint="The same page in each of the blog's languages, for hreflang links and the language switcher (5.35): [{ code, name, href, current, locale }]. For a post, only the languages it is released in; for the home page, every active language. Empty on a blog with one language, or for a post with no translations." {
		var result = [];
		var language = "";
		var sibling = "";
		var languages = [];
		var pageCode = "";
		var siblings = [];
		if (not languagesOn()) {
			return result;
		}
		languages = getTranslations().getLanguages();
		pageCode = len(getPageLanguageCode()) ? getPageLanguageCode() : getTranslations().getMain().code;
		if (arguments.postId gt 0) {
			siblings = getTranslations().getSiblings(arguments.postId);
			if (arrayLen(siblings) lt 2) {
				return result;
			}
			for (sibling in siblings) {
				for (language in languages) {
					if (language.code eq sibling.language and (not sibling.removed) and sibling.released) {
						arrayAppend(result, {
							code: language.code,
							name: language.name,
							locale: language.locale,
							isMain: language.isMain,
							current: language.code eq pageCode,
							href: makeLink(isPage=sibling.isPage ? 1 : 0, postAlias=sibling.alias, datePosted=sibling.datePosted, language=language.isMain ? "main" : language.code)
						});
					}
				}
			}
			return arrayLen(result) gt 1 ? result : [];
		}
		for (language in languages) {
			arrayAppend(result, { code: language.code, name: language.name, locale: language.locale, isMain: language.isMain, current: language.code eq pageCode, href: getHomeLink(language.isMain ? "main" : language.code) });
		}
		return result;
	}

	public string function getAlternateLinksHtml(numeric postId = 0) output="false" hint="The page's hreflang links (5.35): one per language the page is in, itself included, and x-default for the main language's version. Empty on a blog with one language." {
		var links = getAlternateLinks(arguments.postId);
		var html = "";
		var link = "";
		var locale = "";
		for (link in links) {
			html &= '<link rel="alternate" hreflang="' & encodeForHtmlAttribute(link.code) & '" href="' & encodeForHtmlAttribute(link.href) & '" />' & chr(10);
			if (link.isMain) {
				html &= '<link rel="alternate" hreflang="x-default" href="' & encodeForHtmlAttribute(link.href) & '" />' & chr(10);
			}
		}
		for (link in links) {
			locale = reReplace(replace(link.locale, "-", "_", "all"), "[^A-Za-z0-9_]", "", "all");
			if (len(locale)) {
				html &= '<meta property="og:locale' & (link.current ? '' : ':alternate') & '" content="' & locale & '" />' & chr(10);
			}
		}
		return html;
	}

	public string function getLanguageSwitcherHtml(numeric postId = 0) output="false" hint="The language switcher (5.35): a link to the page in each of its languages, each named in its own language, the current one marked. On a page that isn't in a language, its link goes to that language's home page. Empty on a blog with one language." {
		var links = getAlternateLinks(arguments.postId);
		var homes = "";
		var found = false;
		var language = "";
		var link = "";
		var html = "";
		if (not languagesOn()) {
			return "";
		}
		// Every language the blog offers: the page's own version when there is one, otherwise that language's home page.
		homes = getAlternateLinks(0);
		for (language in homes) {
			found = false;
			for (link in links) {
				if (link.code eq language.code) {
					language.href = link.href;
					found = true;
				}
			}
			html &= '<li><a href="' & encodeForHtmlAttribute(language.href) & '" hreflang="' & encodeForHtmlAttribute(language.code) & '" lang="' & encodeForHtmlAttribute(language.code) & '"' & (language.current ? ' aria-current="true" class="galaxieLanguageCurrent"' : '') & '>' & encodeForHtml(language.name) & '</a></li>';
		}
		return '<nav class="galaxieLanguageSwitcher" aria-label="' & encodeForHtmlAttribute(t("language.switcher")) & '"><ul>' & html & '</ul></nav>';
	}

	public string function postLanguageHql(string alias = "Post") output="false" hint="An HQL condition for lists in the page's language (5.35): ' AND Post.Language = ''fr'' ', or for the main language the posts with no language. Empty on a blog with one language. The codes are checked when a language is saved (Translations.cfc), so they are safe to write into the query." {
		var code = "";
		if (not hasExtraLanguages() or not reFind("^[A-Za-z]{1,30}$", arguments.alias)) {
			return "";
		}
		code = reReplace(getPageLanguageCode(), "[^A-Za-z0-9-]", "", "all");
		if (len(code)) {
			return " AND #arguments.alias#.Language = '#code#' ";
		}
		code = reReplace(getTranslations().getMain().code, "[^A-Za-z0-9-]", "", "all");
		return " AND (#arguments.alias#.Language IS NULL OR #arguments.alias#.Language = '' OR #arguments.alias#.Language = '#code#') ";
	}

	public string function getHomeLink(string language = "" hint="A language code, main, or empty for the page's language.") output="false" hint="The home page's address in a language: the blog's address, with /fr/ for another language." {
		return addLanguagePrefix(makeRewriteRuleSafeLink(instance.blogUrl), arguments.language);
	}

	public string function t(required string key, struct values = {}, string language = "") output="false" hint="The text for key in the page's language (Language.cfc t()): application.blog.t('comments.count', {count: 3})." {
		if (structKeyExists(request, "galaxieShowText") and request.galaxieShowText eq arguments.key) {
			return markText(getLanguage().t(arguments.key, arguments.values, len(arguments.language) ? arguments.language : getPageLanguage()));
		}
		return getLanguage().t(arguments.key, arguments.values, len(arguments.language) ? arguments.language : getPageLanguage());
	}

	public string function markText(required string text) output="false" hint="The phrase the Wording editor asked to see (?showText=, Application.cfc showTextRequest), between two characters that can't be seen. They come through HTML, attribute and JavaScript encoding, where a tag would not; assets/js/galaxieShowText.js takes them out and highlights what was between them." {
		return chr(8291) & arguments.text & chr(8292);
	}

	public string function getShowTextScript() output="false" hint="The script that highlights the phrase, on a page asked for with ?showText= only." {
		var phrase = getLanguage().getTextFor(getPageLanguage(), request.galaxieShowText);
		// A phrase that isn't filled in with anything also comes from the api (the shop's labels, a message): the script marks it there.
		phrase = structKeyExists(phrase, request.galaxieShowText) and isSimpleValue(phrase[request.galaxieShowText]) and not find("{", phrase[request.galaxieShowText]) ? phrase[request.galaxieShowText] : "";
		return '<script src="' & application.baseUrl & '/assets/js/galaxieShowText.js?v=' & encodeForUrl(getVersion()) & '" data-key="' & encodeForHtmlAttribute(request.galaxieShowText) & '" data-phrase="' & encodeForHtmlAttribute(phrase) & '"></script>';
	}

	public string function getPageTextScript() output="false" hint="A script tag that gives the page's own JavaScript its words: window.galaxieText (the js. and comments. keys, and the words of the sign-in, shop, booking and form scripts that aren't the English they have themselves, in the page's language) and window.galaxieT(key, values), which works as t() does." {
		var pageLanguage = getPageLanguage();
		var words = "";
		var key = "";
		var json = [];
		var script = "";
		var form = "";
		var showing = structKeyExists(request, "galaxieShowText");
		// The same for every page in a language, so it is made once per language and kept (the text files are read once too).
		if (not structKeyExists(variables, "pageTextScriptKept")) {
			variables.pageTextScriptKept = {};
		}
		if (not showing and structKeyExists(variables.pageTextScriptKept, pageLanguage)) {
			return variables.pageTextScriptKept[pageLanguage];
		}
		words = getLanguage().getTextFor(pageLanguage, "js.,comments.");
		// Signing in, My account, the shop, bookings, events, forms and documents: their scripts have the English, so only other words are sent.
		structAppend(words, getLanguage().getChangedTextFor(pageLanguage, "signin.,account.,shop.,booking.,rsvp.,forms.,documents.,member.somethingWrong"), true);
		// The Wording editor's See it (?showText=): the one phrase marked, for the scripts that write it too. Never kept.
		if (showing) {
			if (reFindNoCase("^(js|comments|signin|account|shop|booking|rsvp|forms|documents|member)\.", request.galaxieShowText)) {
				words[request.galaxieShowText] = getLanguage().getTextFor(pageLanguage, request.galaxieShowText)[request.galaxieShowText];
				if (isStruct(words[request.galaxieShowText])) {
					words[request.galaxieShowText] = duplicate(words[request.galaxieShowText]);
					for (form in words[request.galaxieShowText]) {
						words[request.galaxieShowText][form] = markText(words[request.galaxieShowText][form]);
					}
				} else {
					words[request.galaxieShowText] = markText(words[request.galaxieShowText]);
				}
			}
		}
		// Built by hand, as serializeJSON turns text that looks like a number into a number on Adobe ColdFusion, and upper-cases keys.
		for (key in words) {
			arrayAppend(json, jsText(key) & ":" & (isStruct(words[key]) ? jsPluralText(words[key]) : jsText(words[key])));
		}
		script = '<script>window.galaxieText={' & arrayToList(json, ",") & '};'
			& 'window.galaxieT=function(k,v){var e=window.galaxieText[k];v=v||{};if(e==null){return k;}'
			& 'if(typeof e==="object"){var n=Number(v.count);e=(n===0&&e.zero!=null)?e.zero:(e[new Intl.PluralRules(document.documentElement.lang||"en").select(n)]||e.other||e.one||"");}'
			& 'return String(e).replace(/\{(\w+)\}/g,function(m,x){return v[x]!=null?v[x]:m;});};</script>';
		if (showing) {
			return script & getShowTextScript();
		}
		if (structCount(variables.pageTextScriptKept) lt 100) {
			variables.pageTextScriptKept[pageLanguage] = script;
		}
		return script;
	}

	public string function getKendoTextScript() output="false" hint="A script tag that gives Kendo's calendar, pager, window buttons and lists their words (the calendar., pager., window. and list. keys) on a page that isn't in English, the blog's main language or not. Empty on an English page: Kendo has the English itself." {
		var pageLanguage = getPageLanguage();
		var keptAs = "kendo|" & pageLanguage;
		var words = [];
		var lists = { "calendar.months": 12, "calendar.monthsShort": 12, "calendar.days": 7, "calendar.daysShort": 7, "calendar.daysMin": 7 };
		var key = "";
		var said = "";
		var i = 0;
		var names = [];
		var script = "";
		if (listFirst(pageLanguage, "-") eq "en") {
			return "";
		}
		if (structKeyExists(variables, "pageTextScriptKept") and structKeyExists(variables.pageTextScriptKept, keptAs)) {
			return variables.pageTextScriptKept[keptAs];
		}
		// Only the words that differ from the English: Kendo has those itself, or its own language file may have better.
		for (key in ["calendar.months", "calendar.monthsShort", "calendar.days", "calendar.daysShort", "calendar.daysMin", "calendar.previous", "calendar.next", "pager.first", "pager.previous", "pager.next", "pager.last", "pager.morePages", "window.maximize", "window.minimize", "window.restore", "window.refresh", "window.pin", "window.unpin", "form.close", "list.noData", "list.clear", "list.remove"]) {
			// Not through t(): this script is kept, so it never holds a phrase marked for the Wording editor.
			said = getLanguage().t(key, {}, pageLanguage);
			if (compare(said, getLanguage().t(key, {}, "en")) eq 0) {
				continue;
			}
			if (structKeyExists(lists, key)) {
				names = listToArray(said);
				// A list with a name too many or too few (the owner's wording) would name the wrong days: Kendo's own are kept.
				if (arrayLen(names) neq lists[key]) {
					continue;
				}
				for (i = 1; i lte arrayLen(names); i++) {
					names[i] = jsText(trim(names[i]));
				}
				arrayAppend(words, jsText(key) & ":[" & arrayToList(names, ",") & "]");
			} else {
				arrayAppend(words, jsText(key) & ":" & jsText(said));
			}
		}
		script = '<script>(function(w,name,first,full){function go(){var k=window.kendo,$=window.jQuery;if(!k||!k.ui){return;}'
			// The calendar: Kendo's own culture when its file is there, else a copy of the English one, with our names.
			& 'var c=$.extend(true,{},k.cultures[name]||k.cultures["en-US"],{name:name}),s=c.calendars.standard;s.firstDay=first;if(full){s.patterns.D=full;}'
			& 'function names(o,p,q){if(w[q]){o[p]=w[q];}}names(s.months,"names","calendar.months");names(s.months,"namesAbbr","calendar.monthsShort");names(s.days,"names","calendar.days");names(s.days,"namesAbbr","calendar.daysShort");names(s.days,"namesShort","calendar.daysMin");'
			& 'k.cultures[name]=c;k.culture(name);'
			// Words Kendo has as options.
			& 'function say(widget,o){var u=k.ui[widget],m,p;if(!u||!u.fn.options){return;}m=u.fn.options.messages=$.extend({},u.fn.options.messages);for(p in o){if(w[o[p]]){m[p]=w[o[p]];}}if(o.noData&&w[o.noData]&&typeof u.fn.options.noDataTemplate==="string"){u.fn.options.noDataTemplate=w[o.noData];}}'
			& 'say("Pager",{first:"pager.first",previous:"pager.previous",next:"pager.next",last:"pager.last",morePages:"pager.morePages",refresh:"window.refresh"});'
			& '$.each(["MultiSelect","DropDownList","ComboBox","AutoComplete"],function(i,n){say(n,{noData:"list.noData",clear:"list.clear",deleteTag:"list.remove"});});'
			// Words Kendo writes into the page itself: the labels are changed each time it has drawn them.
			& 'function after(widget,method,f){var u=k.ui[widget],old=u&&u.fn[method];if(typeof old!=="function"){return;}u.fn[method]=function(){var r=old.apply(this,arguments);try{f(this);}catch(e){}return r;};}'
			& 'function label(box,o){for(var p in o){if(w[o[p]]){box.find(p).closest("a,button").attr("aria-label",w[o[p]]);}}}'
			& 'var icons={".k-i-close":"form.close",".k-i-window-maximize":"window.maximize",".k-i-window-minimize":"window.minimize",".k-i-window-restore":"window.restore",".k-i-refresh":"window.refresh",".k-i-pin":"window.pin",".k-i-unpin":"window.unpin"};'
			& '$.each(["_actions","maximize","minimize","restore","pin","unpin"],function(i,m){after("Window",m,function(x){label(x.wrapper.children(".k-window-titlebar").find(".k-window-actions"),icons);});});'
			& 'after("Calendar","_header",function(x){label(x.element,{".k-nav-prev":"calendar.previous",".k-nav-next":"calendar.next"});});'
			// Kendo may be deferred: then this is the first thing that runs once the page is read, before anything is made with it.
			& '}if(window.kendo){go();}else{jQuery(go);}})({' & arrayToList(words, ",") & '},' & jsText(getLanguage().getRegionCode(pageLanguage)) & ',' & getLanguage().getFirstDay(pageLanguage) & ',' & jsText(getLanguage().getKendoFullDate(pageLanguage)) & ');</script>';
		if (not structKeyExists(variables, "pageTextScriptKept")) {
			variables.pageTextScriptKept = {};
		}
		if (structCount(variables.pageTextScriptKept) lt 100) {
			variables.pageTextScriptKept[keptAs] = script;
		}
		return script;
	}

	private string function jsText(required string value) output="false" {
		// A JSON string, safe inside a script tag: < and > and & as \u escapes, so text can't close the tag.
		return '"' & replaceList(arguments.value, '\,",#chr(10)#,#chr(13)#,<,>,&,#chr(8232)#,#chr(8233)#', '\\,\",\n,\r,\u003c,\u003e,\u0026,\u2028,\u2029') & '"';
	}

	private string function jsPluralText(required struct forms) output="false" {
		var parts = [];
		var pluralForm = "";
		for (pluralForm in arguments.forms) {
			arrayAppend(parts, jsText(lCase(pluralForm)) & ":" & jsText(arguments.forms[pluralForm]));
		}
		return "{" & arrayToList(parts, ",") & "}";
	}

	public string function formatZoned(required any moment, required string pattern, string language = "") output="false" hint="A moment in a time zone (java ZonedDateTime) by an English pattern, written the page language's way (Language.cfc formatZoned)." {
		return getLanguage().formatZoned(arguments.moment, arguments.pattern, len(arguments.language) ? arguments.language : getPageLanguage());
	}

	public string function formatPageDate(required any value, string style = "long", string language = "") output="false" hint="A date in the page's language: short, medium, long or full." {
		return getLanguage().formatDate(arguments.value, arguments.style, getLanguageLocale(arguments.language));
	}

	public string function formatPageShortDate(required any value, string language = "") output="false" hint="A short date in the page's language, its year left out when it is this year (Dec 19; Dec 19, 2025), as the side bar's lists show them." {
		if (not isDate(arguments.value)) {
			return "";
		}
		return formatPageDate(arguments.value, year(arguments.value) eq year(now()) ? "monthDay" : "medium", arguments.language);
	}

	public string function formatPageMonth(required any value, string language = "") output="false" hint="A date's short month name in the page's language (Dec), for the date badges on cards." {
		return getLanguage().formatMonth(arguments.value, getLanguageLocale(arguments.language));
	}

	public string function formatPageMonthYear(required any value, string language = "") output="false" hint="A month and its year in the page's language (December 2026, décembre 2026), for the monthly archives." {
		return getLanguage().formatDate(arguments.value, "monthYear", getLanguageLocale(arguments.language));
	}

	public string function formatPageTime(required any value, string language = "") output="false" hint="A time of day in the page's language." {
		return getLanguage().formatTime(arguments.value, getLanguageLocale(arguments.language));
	}

	public string function formatPageNumber(required any value, numeric decimals = -1, string language = "") output="false" hint="A number with the page language's separators." {
		return getLanguage().formatNumber(arguments.value, arguments.decimals, getLanguageLocale(arguments.language));
	}

	public any function getStatistics() output="false" hint="The Statistics window's numbers and the visitor log's daily summary (models/services/Statistics.cfc, 2026-12-17), created on first use like getAdminHome." {
		if (not structKeyExists(variables, "statisticsObj")) {
			lock name="galaxieStatisticsCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "statisticsObj")) {
					variables.statisticsObj = createObject("component", application.modelsComponentPath & ".services.Statistics").init();
				}
			}
		}
		return variables.statisticsObj;
	}

	public boolean function isProductionSite() output="false" hint="Blog Settings, Is Production (2026-11-18). Unchecked means a development site: no IndexNow, empty feeds and sitemap, no Google Analytics, no hello to galaxieblog.org, and a post's email goes only to the blog's own address." {
		var isProd = application.BlogDbObj.getIsProd();
		return isNull(isProd) or not isBoolean(isProd) or isProd;
	}

	public numeric function getFeedPostCount() output="false" hint="How many posts the RSS and Atom feeds send (Blog Options, Search Engines, 2026-11-19): 15 unless changed, at most 50." {
		var n = val(application.events.getSetting(0, "feedPostCount", "15"));
		return n lt 1 ? 15 : min(n, 50);
	}

	public void function setFeedPostCount(required any count) output="false" {
		var n = val(arguments.count);
		application.events.setSetting(0, "feedPostCount", n lt 1 ? "15" : toString(min(n, 50)));
	}

	public any function getPostRevisions() output="false" hint="Revision history for posts and pages (models/PostRevisions.cfc, 2026-11-18)." {
		if (not structKeyExists(variables, "postRevisionsObj")) {
			lock name="galaxiePostRevisionsCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "postRevisionsObj")) {
					variables.postRevisionsObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.PostRevisions" : "models.PostRevisions");
				}
			}
		}
		return variables.postRevisionsObj;
	}

	public any function getPostAutosave() output="false" hint="Edit Post's autosave, a crash copy that is never a revision (models/PostAutosave.cfc, 2026-11-18)." {
		if (not structKeyExists(variables, "postAutosaveObj")) {
			lock name="galaxiePostAutosaveCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "postAutosaveObj")) {
					variables.postAutosaveObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.PostAutosave" : "models.PostAutosave");
				}
			}
		}
		return variables.postAutosaveObj;
	}

	public any function getIndexNow() output="false" hint="Tells search engines about new and changed posts (models/IndexNow.cfc, 2026-11-11)." {
		if (not structKeyExists(variables, "indexNowObj")) {
			lock name="galaxieIndexNowCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "indexNowObj")) {
					variables.indexNowObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.IndexNow" : "models.IndexNow");
				}
			}
		}
		return variables.indexNowObj;
	}

	// IndexNow around a change to a post (2026-11-11): the state before, then the send after. Neither ever stops a save.
	// Since 2026-12-10 the state before is taken whether IndexNow is on or not: a live post whose address changed (a new alias, or a
	// new date) keeps its old address as a 301 to the new one (BlogPackage.rememberOldAddress, read by Application.cfc moveOldAddress).
	public struct function indexNowBefore(required any postId) output="false" {
		try {
			if (isNumeric(arguments.postId) and val(arguments.postId) gt 0) {
				return getIndexNow().snapshot(arguments.postId);
			}
		} catch (any cfcatch) {
		}
		return { live: false, url: "" };
	}

	public void function indexNowAfter(required any postId, struct before={ live: false, url: '' }, boolean gone="false") output="false" {
		var after = "";
		try {
			if (isNumeric(arguments.postId)) {
				getIndexNow().changed(arguments.postId, arguments.before, arguments.gone);
			}
		} catch (any cfcatch) {
		}
		// The old address of a post that was live and still is, at a new address: a 301 from now on. Never stops a save.
		try {
			if (isNumeric(arguments.postId) and not arguments.gone and (arguments.before.live ?: false) and len(arguments.before.url ?: "")) {
				after = getIndexNow().snapshot(arguments.postId);
				if (after.live and len(after.url) and after.url neq arguments.before.url) {
					createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init().rememberOldAddress(val(arguments.postId), arguments.before.url, after.url);
				}
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlog", type="warning", text=(request.galaxieLogSite ?: "") & "Post #arguments.postId#: its old address was not kept: #cfcatch.message#");
		}
	}

	public any function getThemeEditor() output="false" hint="The Themes window's saves and the preview draft (models/ThemeEditor.cfc, 5.0), created on first use - kept here like getSetup, so a reinit picks up a changed ThemeEditor.cfc." {
		if (not structKeyExists(variables, "themeEditorObj")) {
			lock name="galaxieThemeEditorCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "themeEditorObj")) {
					variables.themeEditorObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.ThemeEditor" : "models.ThemeEditor");
				}
			}
		}
		return variables.themeEditorObj;
	}

	public any function getScenes() output="false" hint="Galaxie 5 scenes in the database (models/Scenes.cfc, 2026-10-19), created on first use. Kept in this component rather than the application scope, so a reinit (which makes a new application.blog) picks up a changed Scenes.cfc." {
		if (not structKeyExists(variables, "scenesObj")) {
			lock name="galaxieScenesCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "scenesObj")) {
					variables.scenesObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Scenes" : "models.Scenes");
				}
			}
		}
		return variables.scenesObj;
	}

	public any function getHeroes() output="false" hint="What a post's hero is and which picture its cards and sharing use (models/Hero.cfc, 2026-11-05): getHeroes().getHero(postRow). Created on first use, like getScenes." {
		if (not structKeyExists(variables, "heroObj")) {
			lock name="galaxieHeroCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "heroObj")) {
					variables.heroObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Hero" : "models.Hero");
				}
			}
		}
		return variables.heroObj;
	}

	public any function getPrivacy() output="false" hint="The privacy page and the analytics consent banner (models/Privacy.cfc, 2026-10-31). Created on first use, like getAdminNotes." {
		if (not structKeyExists(variables, "privacyObj")) {
			lock name="galaxiePrivacyCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "privacyObj")) {
					variables.privacyObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Privacy" : "models.Privacy");
				}
			}
		}
		return variables.privacyObj;
	}

	public any function getHomeSeo() output="false" hint="The home page's own search title, description, heading, introduction and structured data (models/HomeSeo.cfc, 2026-12-10). Created on first use, like getPrivacy." {
		if (not structKeyExists(variables, "homeSeoObj")) {
			lock name="galaxieHomeSeoCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "homeSeoObj")) {
					variables.homeSeoObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.HomeSeo" : "models.HomeSeo");
				}
			}
		}
		return variables.homeSeoObj;
	}

	public any function getPulse() output="false" hint="Live updates (models/Pulse.cfc, 2026-11-07): the in-memory change log that api/pulse.cfm answers from. Kept in the application scope itself (application.galaxiePulse), not in this component like getEmailLog: application.blog is made again on every request (Application.cfc OnRequestStart), and the log has to last between requests." {
		if (not structKeyExists(application, "galaxiePulse")) {
			lock name="galaxiePulseCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(application, "galaxiePulse")) {
					application.galaxiePulse = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.Pulse" : "models.Pulse");
				}
			}
		}
		return application.galaxiePulse;
	}

	public any function getEmailLog() output="false" hint="The email sent log (models/EmailLog.cfc, 2026-10-31): what the blog sent, written by utils.cfc mail(). Created on first use, like getAdminNotes." {
		if (not structKeyExists(variables, "emailLogObj")) {
			lock name="galaxieEmailLogCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "emailLogObj")) {
					variables.emailLogObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.EmailLog" : "models.EmailLog");
				}
			}
		}
		return variables.emailLogObj;
	}

	public any function getNotificationLog() output="false" hint="The notification log (models/NotificationLog.cfc, 2026-11-16): every notification sent, written by adminActivity and Members.cfc. Created on first use and kept for the life of the application." {
		if (not structKeyExists(variables, "notificationLogObj")) {
			lock name="galaxieNotificationLogCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "notificationLogObj")) {
					variables.notificationLogObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.NotificationLog" : "models.NotificationLog");
				}
			}
		}
		return variables.notificationLogObj;
	}

	public any function getAdminNotes() output="false" hint="Private admin notes on posts, products, orders and the like (models/AdminNotes.cfc, 2026-10-22), created on first use, like getScenes." {
		if (not structKeyExists(variables, "adminNotesObj")) {
			lock name="galaxieAdminNotesCreate_#application.applicationName#" type="exclusive" timeout="10" {
				if (not structKeyExists(variables, "adminNotesObj")) {
					variables.adminNotesObj = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.AdminNotes" : "models.AdminNotes");
				}
			}
		}
		return variables.adminNotesObj;
	}

	public string function errorEmailMode() output="false" hint="'daily' (one summary a night, the default) or 'immediate' (an email for each new error). Falls back to 'immediate' if the summary can't be read, so errors are never silently dropped." {
		try {
			return getErrorDigest().mode();
		} catch (any cfcatch) {
			return "immediate";
		}
	}

	public boolean function mailIsSetUp() output="false" hint="Whether this blog can be expected to send email (2026-10-27, for the menu's Contact): a mail server in Blog Settings, a test email that went through (Blog Settings), or a blog that was upgraded (it sent email before 5.0). A brand-new install shows Contact once mail is set up." {
		if (structKeyExists(application, "galaxieMailIsSetUp")) {
			return application.galaxieMailIsSetUp;
		}
		try {
			application.galaxieMailIsSetUp = len(trim(application.BlogDbObj.getBlogMailServer() ?: "")) gt 0
				or application.events.getSetting(0, "mailTestPassed", "") eq "1"
				or getSetup().isUpgradedBlog();
		} catch (any cfcatch) {
			// When in doubt, keep the menu as it was.
			return true;
		}
		return application.galaxieMailIsSetUp;
	}

	public boolean function isOff(required string feature) output="false" hint="Off switches for the newer page features, to find a slow one by turning them off one at a time (owner, 2026-10-27). galaxie.ini.cfm, [default] section: switchesOff=feedPod,popularPosts (any of: feedPod, eventsPod, visitorTracking, banCheck, autoBan, errorDigest, memberLink, popularPosts, recentReads, postViews, cardEvents). Read once; ?reinit=1 reads it again. Everything is on when the line is missing." {
		var off = {};
		var item = "";
		if (not structKeyExists(application, "galaxieSwitchesOff")) {
			try {
				cfloop(list=getProfileString(application.blogIniPath, 'default', 'switchesOff'), index="item") {
					if (len(trim(item))) {
						off[lCase(trim(item))] = true;
					}
				}
			} catch (any cfcatch) {
			}
			application.galaxieSwitchesOff = off;
		}
		return structKeyExists(application.galaxieSwitchesOff, lCase(arguments.feature));
	}

	public boolean function flushGalaxieCache(required string type hint="Either all, post, comment, bio, font, topMenu, sideBar, pod, comment, or pageCollection", string postId="" hint="Required for a post or a comment", string themeId="" hint="Required for a font, or theme", string contentTemplate="" hint="Required when saving a content template", string relatedPostIdList="" hint="Optional. For a post: the id's of other posts whose cached pages should be cleared too, in addition to the posts that are related to this post right now. Pass in the posts that were related to the post before its related posts were changed or deleted.") output="true" hint="Clears the scope cache. Returns a boolean value to indicate if the cache was cleared" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var cacheFolder = "";
		var postIdToFlush = "";
		var postIdsToFlush = "";
		var thisDirectory = "";
		var thisFileNameOrFilter = "";
		// The lookups kept in memory (2026-11-23): addresses of categories, tags and page collections, the time zone, and which posts
		// exist. Galaxie.cfc is made once per start of the blog now, so these last until something changes; every save that changes them
		// clears the page cache through here, and so a reinit.
		clearMemoryCaches();
		// Flush all of the html cache files. This is used by the Refresh Site button (?reinit=1). These are all of the folders that galaxieCache saves html files to. Each file is rebuilt the next time it is needed.
		if (arguments.type eq 'all') {
			// Each folder on its own: a folder that can't be read doesn't stop the others (2026-10-31).
			cfloop(list="posts,comments,bio,cards,pods,header,footer,fonts,rss,pageCollections,events", index="cacheFolder") {
				try {
					flushGalaxieCacheFiles(application.baseUrl & '/cache/' & cacheFolder, '.cfm');
				} catch (any cfcatch) {
					cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Cache folder not flushed: #cacheFolder# - #cfcatch.message#");
				}
			}
			// Map thumbnails are saved as files, not in the cache folders above, so clear them here too. Only Azure Maps thumbnails are cleared, because they are rebuilt on the next view. Bing Maps thumbnails are left alone, since Bing no longer serves them.
			try {
				cfquery(name="azureMapIds", dbtype="hql") {
					writeOutput(" SELECT new Map (Map.MapId as MapId)
						FROM Map as Map
						WHERE Map.MapProviderRef.MapProviderName = ");
					cfqueryparam(value="Azure Maps", cfsqltype="cf_sql_varchar");
				}
				if (application.oracleEmptyText ?: false) { azureMapIds = application.emptyTextObj.fix(azureMapIds); }
				cfloop(from="1", to=arrayLen(azureMapIds), index="azureIndex") {
					thumbFolder = expandPath(application.baseUrl & "/enclosures/thumbnails/maps");
					thumbMapId = azureMapIds[azureIndex]['MapId'];
					if (directoryExists(thumbFolder)) {
						cfdirectory(action="list", directory=thumbFolder, filter="map-#thumbMapId#*.png", name="azureThumbs");
						cfloop(query="azureThumbs") {
							cffile(action="delete", file="#thumbFolder#/#azureThumbs.name#");
						}
					}
				}
			} catch (any cfcatch) {
			}
			// Flush our cache when a post is made. This clears the files that show this post: the post itself, its comments, the rss feeds and the pods and cards that list posts.
		} else if (arguments.type eq 'post') {
			// A post's translations, kept in memory for the switcher and hreflang links (5.35).
			if (structKeyExists(variables, "translationsObj")) {
				variables.translationsObj.forget();
			}
			// Clear the posts that use this postId. The cached page of a post has a list of its related posts (with their titles and links), so the cached pages of the related posts have to be cleared too. The posts are related in both directions, and the relation may have just been removed (see the relatedPostIdList argument).
			postIdsToFlush = arguments.postId;
			if (isNumeric(arguments.postId)) {
				postIdsToFlush = listAppend(postIdsToFlush, this.posts.getRelatedPostIdList(arguments.postId));
			}
			postIdsToFlush = listAppend(postIdsToFlush, arguments.relatedPostIdList);
			cfloop(list=postIdsToFlush, index="postIdToFlush") {
				thisDirectory = application.baseUrl & '/cache/posts';
				// The cached files are named postId=1+themeId=0 (and +mobile). The plus sign keeps postId=1 from matching postId=10
				thisFileNameOrFilter = 'postId=' & trim(postIdToFlush) & '+';
				// Delete the files
				flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			}
			// Delete the comment files associated with this post
			thisDirectory = application.baseUrl & '/cache/comments';
			thisFileNameOrFilter = 'commentPostId=#arguments.postId#';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the popular post html files in the cache folder. This will clear all of the popularPost files (the desktop and mobile files of every theme).
			thisDirectory = application.baseUrl & '/cache/cards';
			thisFileNameOrFilter = 'popularPosts';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the curated homepage's "All Blogs" cache too - a new/edited/deleted post changes which
			// posts (and how many total exist, which drives its pager) should show there. Missed when that cache was
			// first added - it was only ever flushed by the 'pageCollection' case above, so a plain post save/create
			// never invalidated it, leaving the homepage's "All Blogs" section and its pagination stale until the
			// 24-hour timeout or an unrelated Page Collection change happened to flush it.
			thisDirectory = application.baseUrl & '/cache/cards';
			thisFileNameOrFilter = 'curatedBlogPosts';
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the Page Collection pages too (2026-10-09). A collection page lists its pages' titles, pictures
			// and descriptions, and only shows released ones - so releasing, editing or removing a page changes it. This
			// was only flushed by the 'pageCollection' case above, so on galaxieblog.org four docs pages released after
			// their collection page was cached never appeared on it. Whole folder, same as the 'pageCollection' case:
			// cheap to rebuild, and not worth tracking which collections this post belongs to.
			flushGalaxieCacheFiles(application.baseUrl & '/cache/pageCollections','');
			// The Events page and the Upcoming Events pod too (2026-10-19, for 5.0): they list event posts by title and link,
			// so editing, releasing, unreleasing or deleting a post (or a scheduled release) changes them. They were only cleared
			// when an event itself was saved, so they could be up to an hour out of date.
			flushGalaxieCacheFiles(application.baseUrl & '/cache/events', '.cfm');
			// Delete the post related html files in the cache folder
			thisDirectory = application.baseUrl & '/cache/rss';
			thisFileNameOrFilter = 'postId=#arguments.postId#';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the archives pod when a new post is made. This will delete the archives, archivesDark, monthlyArchives and monthlyArchivesDark files if they exist
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'archives';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the cfblogs rss feed pods when a new post is made. This will delete both the podRssFeed and podRssFeedMobile files if they exist
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'podRssFeed';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the recent posts pod when a new post is made. This will delete both the recentPosts and recentPostsDark files if they exist
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'recentPosts';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the categories (tagCloud) pod when a new post is made. This will delete the tagCloud files if they exist
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'tagCloud';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the monthly archives pod. The file is named monthyArchives, and the archives filter above will not match it when the file system is case sensitive.
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'monthyArchives';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the pages pod. A page is saved with this function too and the pod lists all of the pages.
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'pagePod';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the recent comments pods. They link to the posts using the title and the alias of the post. This will delete the recentCommentsDiv and recentCommentsPanel files.
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'recentComments';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete all of the RSS html files
			thisDirectory = application.baseUrl & '/cache/rss';
			thisFileNameOrFilter = '';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'bio') {
			// Delete all of the bio related html files in the cache folder.
			thisDirectory = application.baseUrl & '/cache/bio';
			// The filter is an empty string to delete everything within the bio folder
			thisFileNameOrFilter = '';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'category') {
			// Delete the archives pod. This will delete all of the archives related files.
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'archives';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'comment') {
			// Live updates (2026-11-07): pages showing this post's comments, or the Recent Comments pod, fetch them again. Every
			// change to a post's comments comes through here (a new comment, approving, editing, deleting).
			try {
				getPulse().touch("comments", { "postId": val(arguments.postId) });
			} catch (any cfcatch) {
			}
			// Delete the recent comments pod related html files in the cache folder. Note: the recent comments pod is not dependent on a postId
			thisDirectory = application.baseUrl & '/cache/pods';
			thisFileNameOrFilter = 'recentComments';
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Delete the recent post comments related html files in the cache folder. This should delete both the mobile and desktop comment
			thisDirectory = application.baseUrl & '/cache/comments';
			thisFileNameOrFilter = 'commentPostId=' & arguments.postId;
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'content') {
			switch (arguments.contentTemplate) {
				case "compositeFooter":
					// Delete the footer html files in the cache folder. The filter should catch both mobile and desktop cache files if they exist
					thisDirectory = application.baseUrl & '/cache/footer';
					// The footer cache files are named by buildCacheKey (includes/helpers/page.cfm): footerThemeId={themeId}[Mobile].cfm. This filter was 'footerHtml=' from before the key became theme-aware, so saving the Composite Footer never cleared the cached footer (found 2026-10-11 on gregoryalexander.com). A footer saved for all themes (no ThemeRef) shows on every theme, so clear every theme's footer.
					thisFileNameOrFilter = 'footerThemeId=';
					// Delete the files
					flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
					break;
				case "navigationMenu":
					// Refresh the topMenu
					flushGalaxieCache('topMenu', arguments.themeId);
					break;
				case "categoriesPod":
					thisDirectory = application.baseUrl & '/cache/pods';
					thisFileNameOrFilter = 'archives';
					// Delete the files
					flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
					break;
				case "monthlyArchivesPod":
					thisDirectory = application.baseUrl & '/cache/pods';
					thisFileNameOrFilter = 'archives';
					// Delete the files
					flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
					break;
				case "recentCommentsPod":
					thisDirectory = application.baseUrl & '/cache/pods';
					thisFileNameOrFilter = 'recentComments';
					// Delete the files
					flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
					break;
				case "recentPostsPod":
					thisDirectory = application.baseUrl & '/cache/pods';
					thisFileNameOrFilter = 'recentPosts';
					// Delete the files
					flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
					break;
				// 5.0 (2026-10-19): the About and Bio windows' own text.
				case "aboutWindow":
				case "bioWindow":
					flushGalaxieCache('bio');
					break;
			}
		} else if (arguments.type eq 'font') {
			// Delete the font related html files in the cache folder. Every font template should have an associated themeId. The filter should catch both mobile and desktop cache files if they exist
			thisDirectory = application.baseUrl & '/cache/fonts';
			thisFileNameOrFilter = 'fontThemeId=' & arguments.themeId;
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'footer') {
			// Delete the footer html files in the cache folder. The filter should catch both mobile and desktop cache files if they exist
			thisDirectory = application.baseUrl & '/cache/footer';
			// See buildCacheKey: the files are footerThemeId={themeId}[Mobile].cfm (this was 'footerHtml=', which never matched).
			thisFileNameOrFilter = 'footerThemeId=' & arguments.themeId;
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'theme') {
			// Delete theme related bio related html files in the cache folder.
			thisDirectory = application.baseUrl & '/cache/bio';
			// The filter will match all themeId's within the bio folder
			thisFileNameOrFilter = 'themeId=' & arguments.themeId;
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Clear the posts that use this themeId
			thisDirectory = application.baseUrl & '/cache/posts';
			// This filter will match all posts that use this theme
			thisFileNameOrFilter = 'themeId=' & arguments.themeId;
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// Recursively call this method to clear everything else that requires a themeId
			// Refresh the font
			flushGalaxieCache('font', arguments.themeId);
			// Refresh the footer
			flushGalaxieCache('footer', arguments.themeId);
			// Refresh the topMenu
			flushGalaxieCache('topMenu', arguments.themeId);
		} else if (arguments.type eq 'topMenu') {
			// Delete the topMenu related html files in the cache folder. Every topMendu template should have an associated themeId. The filter should catch both mobile and desktop cache files if they exist
			thisDirectory = application.baseUrl & '/cache/header';
			thisFileNameOrFilter = 'topMenuThemeId=' & arguments.themeId;
			// Delete the files
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
		} else if (arguments.type eq 'pageCollection') {
			// Delete every Page Collection detail/listing cache file - curatedHomepageContentHtml.cfm's own
			// "pageCollectionDetail{id}" and "pageCollectionListCurated/BrowseAll" caches (pageCollectionContentHtml.cfm,
			// pageCollectionListContentHtml.cfm). Coarse on purpose (no filter, deletes the whole folder), same as
			// every other type here - Page Collection edits are rare admin actions, not worth tracking which single
			// collection changed. Called from every Page Collection mutator (save/delete/add pages/member order/hero
			// image) and from saveHomepageSettings, since Configure Homepage's own picks and toggles change which
			// Collections are featured and how many rows Blog Posts gets.
			thisDirectory = application.baseUrl & '/cache/pageCollections';
			flushGalaxieCacheFiles(thisDirectory,'');
			// The curated homepage's "All Blogs" cache (curatedHomepageContentHtml.cfm) bakes in the Blog Posts
			// row budget, which shrinks/grows based on how many Featured Pages/Collections rows are showing - so a
			// Page Collection change (or a Configure Homepage save) can change it too, not just a new post.
			thisDirectory = application.baseUrl & '/cache/cards';
			thisFileNameOrFilter = 'curatedBlogPosts';
			flushGalaxieCacheFiles(thisDirectory,thisFileNameOrFilter);
			// 2026-10-10: the top menu lists the collections marked Show in Menu, by title and in Menu Order, so a
			// collection change can change the menu too - every theme's cached menu (desktop and mobile).
			flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu');
		} else if (arguments.type eq 'menu') {
			// 2026-10-10: Configure Menu saved (links or labels) - every theme's cached top menu, desktop and mobile.
			flushGalaxieCacheFiles(application.baseUrl & '/cache/header', 'topMenu');
		}
		return 1;
	}

	public boolean function flushGalaxieCacheFiles(required string directory, string fileFilter="", boolean recursive="false") output="false" hint="Loops through files and deletes the cache files in a directory using the file name or a filter. When using GalaxieCache, the file name will be the name of the cache. Returns a boolean value to indicate if the function was run. Important note- for safety, you should only store the cache files in their own dedicated directory." {
		// Files that match a fileName or filter will be deleted. To delete all of the cache files in a directory, don't supply a string.
		// Set to true if you want to recursively delete files
		// There is nothing to delete if the cache folder does not exist yet. Don't throw an error, as this is used when saving a post and the post has already been saved.
		if (not directoryExists(expandPath(arguments.directory))) {
			return 1;
		}
		// Note: be careful if you don't specify a fileFilter as you may delete all of the files in a directory. If they are cache files, it is not a huge deal as they will be recreated again when someone visits a page when using Galaxie Cache.
		if (len(arguments.fileFilter)) {
			// Get the files that match the supplied file name or filter.
			cfdirectory(action="list", directory=expandPath(arguments.directory), recurse=arguments.recursive, filter="*#arguments.fileFilter#*", name="cacheFiles");
		} else {
			// Get all of the files within the directory
			cfdirectory(action="list", directory=expandPath(arguments.directory), recurse=arguments.recursive, name="cacheFiles");
		}
		// Loop through the files found in the directory. One file that can't be deleted (held open on Windows, owned by another
		// user on Linux) is logged and skipped (2026-10-31): it used to stop the whole flush, so a reinit left every folder after it -
		// the card lists among them - showing old pages.
		cfloop(query="cacheFiles") {
			try {
				lock name=arguments.directory type="exclusive" timeout="30" {
					cffile(action="delete", file="#expandPath(arguments.directory)#/#name#");
				}
			} catch (any cfcatch) {
				cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Cache file not deleted: #arguments.directory#/#name# - #cfcatch.message#");
			}
		}
		return 1;
	}

	public boolean function getDisableCache() output="yes" hint="Determines whether the cache should be disabled. This is used to refresh the contents of the site when needed. I expect this function to become more complex to allow for granular caching in the future" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var disableCache = "";
		param name="disableCache" default="false";
		// Disable the cache when the URL argument is found
		if (structKeyExists(URL, "disableCache")) {
			disableCache = true;
		} else {
			disableCache = application.disableCache;
		}
		return disableCache;
	}

	// //*****************************************************************************************
	// 	Generic blog functions
	// //******************************************************************************************

	// Date and time functions.
	// 2026-10-12: the blog's clock follows a real time zone, so daylight saving time is automatic. Before this, Blog Settings
	// stored the time zone as a bare number of hours (eg. -8), and blogNow() added a fixed offset between the blog and the
	// server that never changed, so the clock was an hour off for half of the year. A post released by hand then looked
	// scheduled for the future: the editor didn't offer to email the subscribers, and savePost scheduled a release for it.
	// Now Blog Settings saves a Java time zone id (eg. America/Los_Angeles); a blog that still has one of the old numbers is
	// mapped to the usual zone for it (see getBlogTimeZoneId). The difference from the server is worked out for each moment
	// from the server's own time zone (the JVM's), so the saved server time zone and offset are only used by a blog that has
	// no time zone set at all.
	public string function getBlogTimeZoneId() output="false" hint="The blog's Java time zone id (eg. America/Los_Angeles), from Blog Settings. An old numeric setting (eg. -8) is mapped to the usual daylight-saving zone for that offset - the same id the Blog Settings dropdown uses, so it shows as selected there - or else the first zone the JVM has with that offset. Returns an empty string when no time zone is set." {
		var setting = application.BlogDbObj.getBlogTimeZone();
		var javaTimeZone = createObject("java", "java.util.TimeZone");
		var usualZoneByOffset = {
			"-10": "Pacific/Honolulu", "-9": "US/Alaska", "-8": "America/Los_Angeles", "-7": "US/Mountain",
			"-6": "US/Central", "-5": "US/Eastern", "-4": "Canada/Atlantic", "-3.5": "Canada/Newfoundland",
			"-3": "America/Sao_Paulo", "0": "Europe/London", "1": "Europe/Amsterdam", "2": "Europe/Athens", "3": "Europe/Moscow",
			"5.5": "Asia/Calcutta", "8": "Asia/Hong_Kong", "9": "Asia/Tokyo", "9.5": "Australia/Adelaide", "10": "Australia/Canberra",
			"12": "Pacific/Auckland"
		};
		var offsetKey = "";
		var zonesWithOffset = "";
		var zoneId = "";
		if (isNull(setting) or not len(trim(setting))) {
			return "";
		}
		setting = trim(setting);
		// blogNow() calls this many times on every page, so remember the answer for each setting (it never changes).
		if (not structKeyExists(variables, "blogTimeZoneIdCache")) {
			variables.blogTimeZoneIdCache = {};
		}
		if (structKeyExists(variables.blogTimeZoneIdCache, setting)) {
			return variables.blogTimeZoneIdCache[setting];
		}
		if (not isNumeric(setting)) {
			// A time zone id. getTimeZone() returns GMT for an id it doesn't know, so check that it really exists.
			if (arrayFindNoCase(javaTimeZone.getAvailableIDs(), setting)) {
				zoneId = setting;
			}
		} else {
			// An old numeric setting
			offsetKey = toString(val(setting));
			if (structKeyExists(usualZoneByOffset, offsetKey)) {
				zoneId = usualZoneByOffset[offsetKey];
			} else {
				zonesWithOffset = javaTimeZone.getAvailableIDs(javacast("int", val(setting) * 3600000));
				if (arrayLen(zonesWithOffset)) {
					zoneId = zonesWithOffset[1];
				}
			}
		}
		variables.blogTimeZoneIdCache[setting] = zoneId;
		return zoneId;
	}

	public any function getServerJavaTimeZone() output="false" hint="The java.util.TimeZone that now() and the date functions use on this server. Lucee has its own time zone setting, which can differ from the JVM's; Adobe ColdFusion uses the JVM's." {
		// BoxLang's CFML compatibility module says it is Lucee too, but its page context has no getTimeZone; BoxLang uses the JVM's, like Adobe ColdFusion.
		if (structKeyExists(server, "lucee") and not structKeyExists(server, "boxlang")) {
			return getPageContext().getTimeZone();
		}
		return createObject("java", "java.util.TimeZone").getDefault();
	}

	private numeric function getBlogServerOffsetSeconds(date dateTime=now() hint="A server date/time.") output="false" hint="Seconds to add to a server date/time to get the blog's date/time at that moment, daylight saving time included. Falls back to the fixed offset saved in Blog Settings when no blog time zone is set." {
		var blogTimeZoneId = getBlogTimeZoneId();
		var javaTimeZone = createObject("java", "java.util.TimeZone");
		var instant = 0;
		var savedOffset = "";
		if (not len(blogTimeZoneId)) {
			savedOffset = application.BlogDbObj.getBlogServerTimeZoneOffset();
			return (isNull(savedOffset) or not isNumeric(savedOffset)) ? 0 : savedOffset * 3600;
		}
		instant = parseDateTime(arguments.dateTime).getTime();
		return (javaTimeZone.getTimeZone(blogTimeZoneId).getOffset(javacast("long", instant)) - getServerJavaTimeZone().getOffset(javacast("long", instant))) / 1000;
	}

	public date function blogNow() output="false" hint="The current date and time in the blog's time zone (Blog Settings), daylight saving time included." {
		var serverNow = now();
		return dateAdd("s", getBlogServerOffsetSeconds(serverNow), serverNow);
	}

	public date function getBlogDateTime(required date dateTime) output="false" hint="Takes a server date/time and returns what time it is for the blog at that moment." {
		return dateAdd("s", getBlogServerOffsetSeconds(arguments.dateTime), arguments.dateTime);
	}

	public date function getServerDateTime(required date dateTime) output="false" hint="Takes a date/time in the blog's time zone (eg. a post's release time) and returns the server's date/time for that moment. Used to schedule tasks on the server (cfschedule runs on server time)." {
		// The offset at the blog time itself is close enough: it can only be wrong within the hour a clock change happens.
		return dateAdd("s", -getBlogServerOffsetSeconds(arguments.dateTime), arguments.dateTime);
	}

	public string function utcToBlogTime(required date utc hint="A date and time in UTC") output="false" hint="What time it was for the blog at that moment, as yyyy-mm-ddTHH:nn:ss (2026-12-28). It uses the blog's offset of that date: a summer date read in winter keeps its hour." {
		var blogZoneId = getBlogTimeZoneId();
		var zone = len(blogZoneId) ? createObject("java", "java.util.TimeZone").getTimeZone(blogZoneId) : getServerJavaTimeZone();
		var moment = createObject("java", "java.time.LocalDateTime").parse(dateTimeFormat(arguments.utc, "yyyy-mm-dd'T'HH:nn:ss"));
		var epochSeconds = moment.toEpochSecond(createObject("java", "java.time.ZoneOffset").UTC);
		var offsetSeconds = zone.getOffset(javacast("long", epochSeconds * 1000)) / 1000;
		// With the seconds always there: LocalDateTime leaves them out when they are 0.
		return left(moment.plusSeconds(javacast("long", offsetSeconds)).toString() & ":00", 19);
	}

	// File and paths
	public string function getRootUrl() output="false" hint="Simple helper function to get root url." {
		var theURL = replace(instance.blogUrl, "index.cfm", "");
		// Return it
		return theURL;
	}

	// ********************************************************************************************************
	// 	Links
	// *********************************************************************************************************

	public string function makeCategoryLink(required numeric categoryId, string language = "" hint="The language of the page linked to (5.35): a code, main, or empty for the page's language.") output="false" hint="Generates links for a category." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var categoryLink = "";
		var Data = [];
		// // make sure the cache exists //
		if (not structKeyExists(variables, "catAliasCache")) {
			variables.catAliasCache = structNew();
		}
		if (structKeyExists(variables.catAliasCache, arguments.categoryId)) {
			return addLanguagePrefix(variables.catAliasCache[arguments.categoryId], arguments.language);
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				CategoryAlias as CategoryAlias
				)
				FROM
				Category as Category
				WHERE 0=0
				AND CategoryId = ");
			cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.categoryId, maxlength="35");
			writeOutput(" AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			categoryLink = instance.blogUrl & '/' & Data[1]["CategoryAlias"];
		} else {
			categoryLink = instance.blogUrl & '?mode=cat&amp;categoryId=' & arguments.categoryId;
		}
		// Make the link safe for server side rewrite rules
		variables.catAliasCache[arguments.categoryId] = makeRewriteRuleSafeLink(categoryLink);
		// Return it, in the page's language (/fr/voyages, 5.35)
		return addLanguagePrefix(variables.catAliasCache[arguments.categoryId], arguments.language);
	}

	public string function makeTagLink(required numeric tagId, string language = "" hint="As in makeCategoryLink.") output="false" hint="Generates links for a tag." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var tagLink = "";
		var Data = [];
		// // make sure the cache exists //
		if (not structKeyExists(variables, "tagAliasCache")) {
			variables.tagAliasCache = structNew();
		}
		if (structKeyExists(variables.tagAliasCache, arguments.tagId)) {
			return addLanguagePrefix(variables.tagAliasCache[arguments.tagId], arguments.language);
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				TagAlias as TagAlias
				)
				FROM
				Tag as Tag
				WHERE 0=0
				AND TagId = ");
			cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.tagId, maxlength="35");
			writeOutput(" AND Tag.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			tagLink = instance.blogUrl & '/tag/' & Data[1]["TagAlias"];
		} else {
			tagLink = instance.blogUrl & '?mode=cat&amp;tagId=' & arguments.tagId;
		}
		// Make the link safe for server side rewrite rules
		variables.tagAliasCache[arguments.tagId] = makeRewriteRuleSafeLink(tagLink);
		// Return it, in the page's language (/fr/voyages, 5.35)
		return addLanguagePrefix(variables.tagAliasCache[arguments.tagId], arguments.language);
	}

	public string function cleanIndexPath(required string path hint="A path from the root, without the query string.") output="false" hint="The public form of an address (2026-12-10, SEO audit): /index.cfm (the folder's own page) becomes /, and with a URL rewrite rule in place /index.cfm/a-post becomes /a-post. Redirects use it, so they never send a visitor or a search engine to /index.cfm." {
		var p = reReplaceNoCase(arguments.path, "/index\.cfm$", "/");
		if (isDefined("application.serverRewriteRuleInPlace") and isBoolean(application.serverRewriteRuleInPlace) and application.serverRewriteRuleInPlace) {
			p = reReplaceNoCase(p, "/index\.cfm/", "/");
		}
		return len(p) ? p : "/";
	}

	public string function makeUserLink(required string name) output="false" hint="Generates links for viewing blog posts by user/blog poster." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var link = "";
		link = instance.blogUrl & '/postedby/' & replace(arguments.name," ","_", "all");
		return addLanguagePrefix(makeRewriteRuleSafeLink(link));
	}

	public string function makeLink(string postId="" hint="A postId is required if the postAlias and page arguments are not sent it. This creates a query to the db", string isPage="" hint="This is optional, however, you can skip requiring a query to the database if you pass in the postAlias, isPage and datePosted arguments", string postAlias="" hint="This is optional, however, you can skip requiring a query to the database if you pass in the postAlias, isPage and datePosted arguments", string datePosted="" hint="This is optional, however, you can skip requiring a query to the database if you pass in the postAlias, isPage and datePosted arguments", string commentId="" hint="This is optional and is used when creating comment links", string language="" hint="The post's language (5.35): its code (fr), or main. Looked up with the post when a postId is sent; otherwise empty means the page's language, since a list on a page shows posts in that language.") output="false" hint="Generates links for a post. This requires either a postId or the postAlias and isPage arguments." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var returnStr = "";
		// Include the string utilities.
		StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
		// Preset vars
		param name="isPage" default="";
		param name="postAlias" default="";
		param name="datePosted" default="";
		param name="returnStr" default="";
		if (len(arguments.postId) and isNumeric(arguments.postId)) {
			// Get everything from the db
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Post.PostId as PostId,
					Post.IsPage as IsPage,
					PostUuid as PostUuid,
					PostAlias as PostAlias,
					DatePosted as DatePosted,
					Post.Language as Language)
					FROM Post as Post
					WHERE 0=0
					AND DatePosted IS NOT NULL
					AND PostId = ");
				cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.postId, maxlength="35");
				writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			// cfdump var="#Data#"
			// Set required vars
			if (arrayLen(Data)) {
				isPage = Data[1]["IsPage"];
				postAlias = Data[1]["PostAlias"];
				datePosted = Data[1]["DatePosted"];
				if (not len(arguments.language)) {
					arguments.language = len(Data[1]["Language"] ?: "") ? Data[1]["Language"] : "main";
				}
			}
			// cfif arrayLen(Data)
		} else if (len(arguments.isPage) and len(arguments.postAlias) and len(arguments.datePosted)) {
			isPage = arguments.isPage;
			postAlias = arguments.postAlias;
			datePosted = arguments.datePosted;
		}
		// Set the return string
		if (len(isPage) and len(postAlias) and len(postAlias)) {
			// Pages don't have a date in the URL whereas blog posts do
			if (isPage) {
				returnStr = instance.blogUrl & "/" & postAlias;
			} else {
				returnStr = instance.blogUrl & "/" & year(datePosted) & "/" & month(datePosted) & "/" & day(datePosted) & "/" & postAlias;
			}
		}
		// A translation's address has its language's prefix (/fr/2026/12/19/mon-article, 5.35).
		if (len(returnStr)) {
			returnStr = addLanguagePrefix(returnStr, arguments.language, true);
		}
		// Create comments if necessary
		if (len(arguments.commentId)) {
			// #c and the id, matching the comment's row (id="c60") and every other comment link (2026-10-31; it was #60).
			returnStr = returnStr & "#chr(35)#c" & arguments.commentId;
		}
		// Remove the index.cfm if there is a rewrite rule in place
		if (application.serverRewriteRuleInPlace) {
			returnStr = replaceNoCase(returnStr, '/index.cfm', '');
		}
		// Return it
		return StringUtilsObj.trimStr(makeRewriteRuleSafeLink(returnStr));
	}

	public string function makeCommentLink(string postId, required date datePosted, required string postAlias, required numeric commentId) output="false" hint="Generates links for a comment. We don't  need to cache this as we already have all of the date in the recent comments query object." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var commentLink = "";
		// With more than one language, the post's own language decides its address (/fr/...), as in every other link (5.35).
		if (len(arguments.postId) and hasExtraLanguages()) {
			return makeLink(postId=arguments.postId, commentId=arguments.commentId);
		}
		commentLink = instance.blogUrl & "/" 
			   & year(arguments.datePosted) & "/" 
			   & month(arguments.datePosted) & "/" 
			   & day(arguments.datePosted) & "/" 
			   & arguments.postAlias & "#chr(35)#" 
			   & "c" & commentId;
		return commentLink;
	}

	public string function makeRewriteRuleSafeLink(required any link hint="Pass in the link") output="false" hint="Removes the index.cfm from links. This is necessary for the server side rewrite rule." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var newLink = "";
		if (application.serverRewriteRuleInPlace) {
			newLink = replaceNoCase(arguments.link, '/index.cfm', '');
		} else {
			newLink = arguments.link;
		}
		return newLink;
	}

	public string function makeAlias(required string title) output="false" hint="Formats the title for SES (search engine safe)." {
		// Remove non alphanumeric but keep spaces.
		// // replace the & symbol with the word "and" //
		arguments.title = replace(arguments.title, "&amp;", "and", "all");
		// // remove html entities //
		arguments.title = reReplace(arguments.title, "&[^;]+;", "", "all");
		arguments.title = reReplace(arguments.title,"[^0-9a-zA-Z ]","","all");
		// change spaces to -
		arguments.title = replace(arguments.title," ","-","all");
		return fitAlias(lCase(arguments.title));
	}

	// //************************************************************************************************
	// 		Addresses (5.35): what makeAlias makes of a title, for the address of a new post, page, collection, category or tag.
	// 		Letters with an accent become the plain letter first (makeAlias dropped them: elephant with an accent was "lphant"), and a
	// 		title without a letter or digit of ours (Chinese, Russian, Arabic, an emoji) gets its kind and id: post-12. Addresses stay
	// 		plain ASCII, which every web server and rewrite rule takes. An address that is already in use is never remade here.
	// 		makeAlias itself is as it was: the names of themes and fonts are made with it on every save, and must not change.
	// //**************************************************************************************************

	public string function makeAddress(required string title, string kind = "" hint="post, page, collection, category or tag: with an id, the address of a title that has no letter or digit for one.", numeric id = "0") output="false" hint="The address for a title. Empty when the title has no letter or digit and the id isn't known yet." {
		var made = reReplace(makeAlias(foldLetters(arguments.title)), "^-+", "");
		if (reFind("[a-z0-9]", made)) {
			return made;
		}
		return len(arguments.kind) and arguments.id gt 0 ? arguments.kind & "-" & int(arguments.id) : "";
	}

	public string function foldLetters(required string text) output="false" hint="Letters without their accents (e for e-acute, n for n-tilde), and the few that have no plain letter inside written the usual way: ss, ae, oe, o, l, d, th, i." {
		var folded = createObject("java", "java.text.Normalizer").normalize(javaCast("string", arguments.text), createObject("java", "java.text.Normalizer$Form").valueOf("NFD"));
		var letters = [[223, "ss"], [7838, "SS"], [230, "ae"], [198, "AE"], [339, "oe"], [338, "OE"], [248, "o"], [216, "O"], [322, "l"], [321, "L"], [273, "d"], [272, "D"], [240, "d"], [208, "D"], [254, "th"], [222, "Th"], [305, "i"]];
		var letter = "";
		folded = createObject("java", "java.util.regex.Pattern").compile("\p{M}+").matcher(folded).replaceAll("");
		for (letter in letters) {
			folded = replace(folded, chr(letter[1]), letter[2], "all");
		}
		return folded;
	}

	public string function makePostAddress(required string title, required boolean isPage, numeric postId = "0" hint="0 for a post that isn't saved yet: a title without letters of ours then gives an empty address, and the caller asks again with the id.", string current = "" hint="The address it has: kept when it is already the one for this title.") output="false" hint="The address of a post or page, made from its title: one no other post, page or collection of this blog has." {
		var kind = arguments.isPage ? "page" : "post";
		var made = makeAddress(arguments.title, kind, arguments.postId);
		if (not len(made) or (len(arguments.current) and compare(arguments.current, made) eq 0)) {
			return made;
		}
		// A page's address can't be one a page collection already has: the page would hide the collection (2026-12-08).
		if (arguments.isPage) {
			made = makeUniqueAlias(made, "page", arguments.postId);
		}
		return freePostAlias(made, arguments.postId);
	}

	public string function freePostAlias(required string alias, numeric postId = "0", string ending = "" hint="Kept at the end, eg. -fr for a translation.") output="false" hint="The alias with its ending, with -2, -3 when another post or page that isn't removed has it, never longer than its column." {
		var candidate = fitAlias(arguments.alias, 100 - len(arguments.ending)) & arguments.ending;
		var n = 1;
		while (postAliasTaken(candidate, arguments.postId)) {
			n++;
			candidate = fitAlias(arguments.alias, 100 - len(arguments.ending) - len("-" & n)) & "-" & n & arguments.ending;
		}
		return candidate;
	}

	// These two are functions of their own because Adobe ColdFusion makes a struct written in a while condition only once: the
	// loop asked for the first address again and again, and never ended.
	private boolean function postAliasTaken(required string alias, required numeric postId) output="false" {
		return arrayLen(ormExecuteQuery(
			"SELECT PostId FROM Post as Post WHERE Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# AND Remove = false AND PostAlias = :alias AND PostId != :excludeId",
			{ "alias": arguments.alias, "excludeId": javaCast("int", arguments.postId) }
		)) gt 0;
	}

	private boolean function termAliasTaken(required string entity hint="Category or Tag", required string alias, required numeric id) output="false" {
		return arrayLen(ormExecuteQuery(
			"SELECT t.#arguments.entity#Id FROM #arguments.entity# t WHERE t.BlogRef.BlogId = :blogId AND lower(t.#arguments.entity#Alias) = :alias AND t.#arguments.entity#Id != :excludeId",
			{ "blogId": javaCast("int", application.BlogDbObj.getBlogId()), "alias": lCase(arguments.alias), "excludeId": javaCast("int", arguments.id) }
		)) gt 0;
	}

	public string function makeTermAddress(required string kind hint="category or tag", required string name, numeric id = "0") output="false" hint="The address of a category or tag, made from its name: one no other of its kind has. Empty when the name has no letter or digit for it and the id isn't known yet." {
		var field = arguments.kind eq "category" ? "Category" : "Tag";
		// 50: a longer category or tag address isn't looked up (includes/helpers/parseses.cfm).
		var base = makeAddress(arguments.name, arguments.kind, arguments.id);
		var candidate = fitAlias(base, 50);
		var n = 1;
		if (not len(base)) {
			return "";
		}
		while (termAliasTaken(field, candidate, arguments.id)) {
			n++;
			candidate = fitAlias(base, 50 - len("-" & n)) & "-" & n;
		}
		return candidate;
	}

	public string function fitAlias(required string alias, numeric maxLength="100") output="false" hint="An address (alias) cut to fit its column (2026-11-20): a long title made a post address longer than PostAlias's 100 characters, and the save failed with an error page. Cuts at the last dash that fits, so no word is broken." {
		var cut = arguments.alias;
		if (len(cut) gt arguments.maxLength) {
			cut = left(cut, arguments.maxLength);
			if (mid(arguments.alias, arguments.maxLength + 1, 1) neq "-" and find("-", cut)) {
				cut = reReplace(cut, "-[^-]*$", "");
			}
		}
		return reReplace(cut, "-+$", "");
	}

	// //************************************************************************************************
	// 		Page and Page Collection addresses (2026-12-08). A page and a collection both live at /blog/<alias>, and a
	// 		live page wins (index.cfm), so a collection with the same alias as a page could not be reached: its menu
	// 		link opened the page. A new collection gets "-collection" added when its alias is taken, a page whose
	// 		address is made from its title gets "-page" when a collection already has it, Change Link refuses one,
	// 		and fixPageCollectionAliasClashes moves the collection off any address that is already shared.
	// //**************************************************************************************************

	public boolean function isAliasUsedByPage(required string alias, numeric excludePostId="0") output="false" hint="True when a page that isn't removed (draft or released) has this alias." {
		return arrayLen(ormExecuteQuery(
			"SELECT PostId FROM Post as Post WHERE Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# AND IsPage = true AND Remove = false AND PostAlias = :alias AND PostId != :excludeId",
			{ alias = arguments.alias, excludeId = javaCast("int", arguments.excludePostId) }
		)) gt 0;
	}

	public boolean function isAliasUsedByPageCollection(required string alias, numeric excludePageCollectionId="0") output="false" hint="True when a Page Collection has this alias." {
		return arrayLen(ormExecuteQuery(
			"SELECT PageCollectionId FROM PageCollection as PageCollection WHERE PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# AND CollectionAlias = :alias AND PageCollectionId != :excludeId",
			{ alias = arguments.alias, excludeId = javaCast("int", arguments.excludePageCollectionId) }
		)) gt 0;
	}

	public string function makeUniqueAlias(required string alias, required string kind hint="collection or page", numeric excludeId="0" hint="The PageCollectionId or PostId being saved, so it doesn't clash with itself.") output="false" hint="An alias no page or collection has: the alias itself when it is free, otherwise alias-<suffix>, then alias-<suffix>-2 and so on. kind is collection or page. For a page, the alias itself only has to be free of collections, so two pages keep working as they always have." {
		var excludePostId = arguments.kind eq "page" ? arguments.excludeId : 0;
		var excludePageCollectionId = arguments.kind eq "collection" ? arguments.excludeId : 0;
		var ending = "";
		var candidate = arguments.alias;
		var n = 1;
		if (not len(arguments.alias)) {
			return arguments.alias;
		}
		if (not isAliasUsedByPageCollection(candidate, excludePageCollectionId) and (arguments.kind eq "page" or not isAliasUsedByPage(candidate, excludePostId))) {
			return candidate;
		}
		while (n lt 100) {
			ending = "-" & arguments.kind & (n gt 1 ? "-" & n : "");
			candidate = fitAlias(arguments.alias, 100 - len(ending)) & ending;
			if (not isAliasUsedByPageCollection(candidate, excludePageCollectionId) and not isAliasUsedByPage(candidate, excludePostId)) {
				return candidate;
			}
			n = n + 1;
		}
		return fitAlias(arguments.alias, 60) & "-" & arguments.kind & "-" & left(lCase(replace(createUUID(), "-", "", "all")), 8);
	}

	// //*****************************************************************************************
	// 	CMS Content functions
	// //******************************************************************************************

	// //*****************************************************************************************
	// 	Custom Windows
	// //******************************************************************************************

	public any function getCustomWindowContent(string postId="") output="false" hint="Gets the custom windows for a post" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Get the custom windows from the db
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				CustomWindowContentId as CustomWindowContentId,
				PostRef as PostRef,
				CfincludePath as CfincludePath,
				CustomWindowShortDesc as CustomWindowShortDesc,
				Content as Content,
				ButtonName as ButtonName,
				ButtonLabel as ButtonLabel,
				ButtonOptArgs as ButtonOptArgs,
				WindowName as WindowName,
				WindowTitle as WindowTitle,
				WindowHeight as WindowHeight,
				WindowWidth as WindowWidth
				)
				FROM CustomWindowContent
				WHERE Active = ");
			cfqueryparam(value="1", cfsqltype="bit");
			if (len(arguments.postId)) {
				writeOutput(" AND PostRef = ");
				cfqueryparam(value=arguments.postId, cfsqltype="integer");
			}
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public any function getCustomWindowContentById(required numeric customWindowId) output="false" hint="Handles adding a view to an entry." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Get the custom windows from the db
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				CustomWindowContentId as CustomWindowContentId,
				PostRef as PostRef,
				CfincludePath as CfincludePath,
				CustomWindowShortDesc as CustomWindowShortDesc,
				Content as Content,
				ButtonName as ButtonName,
				ButtonLabel as ButtonLabel,
				ButtonOptArgs as ButtonOptArgs,
				WindowName as WindowName,
				WindowTitle as WindowTitle,
				WindowHeight as WindowHeight,
				WindowWidth as WindowWidth
				)
				FROM CustomWindowContent
				WHERE CustomWindowContentId = ");
			cfqueryparam(value=arguments.customWindowId, cfsqltype="numeric");
			writeOutput(" AND Active = ");
			cfqueryparam(value="1", cfsqltype="bit");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	// //*****************************************************************************************
	// 	Email functions
	// //******************************************************************************************

	public string function getReleasedPostEmailMode() output="false" hint="Blog Options, Subscriber Email (2026-10-12): 'prompt' asks whether to email the subscribers each time a released blog post is saved; 'auto' emails them the first time the post is saved as released. Anything else, including an empty or NULL column on a blog that has not saved its Blog Options since this was added, is 'prompt'. A post scheduled for a later date is always emailed when it goes live (releaseFuturePosts), whatever this returns." {
		var mode = application.BlogOptionDbObj.getReleasedPostEmailMode();
		if (not isNull(mode) and trim(mode) eq "auto") {
			return "auto";
		}
		return "prompt";
	}

	// //************************************************************************************************************
	// 		Generic Blog Table functions
	// //**************************************************************************************************************

	public string function getDbBlogVersion() output="false" hint="Retrieves the value in the blog.BlogVesion column" {
		// Get the current blogId
		cfquery(name="getData", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT BlogId FROM Blog ");
		}
		if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
		// Save the record into the table.
		transaction {
			cfquery(name="getBlogVersion", dbtype="hql") {
				writeOutput(" SELECT BlogVersion
					FROM Blog
					WHERE BlogId = ");
				cfqueryparam(value="1", cfsqltype="integer");
			}
			if (application.oracleEmptyText ?: false) { getBlogVersion = application.emptyTextObj.fix(getBlogVersion); }
		}
		blogVersion = getBlogVersion[1];
		return blogVersion;
	}

	public numeric function updateBlogVersion(required string blogVersion, required string blogVersionName="false") output="false" hint="Updates the blog version in the Blog table. This is used when updating the database to a new version" {
		// Get the current blogId
		cfquery(name="getData", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT BlogId FROM Blog ");
		}
		if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
		// Save the record into the table.
		transaction {
			cfquery(name="updateBlogVersion", dbtype="hql") {
				writeOutput(" UPDATE Blog
					SET BlogVersion = ");
				cfqueryparam(value=arguments.blogVersion, cfsqltype="varchar");
				writeOutput(" ,
					BlogVersionName = ");
				cfqueryparam(value=left(arguments.blogVersionName, 30), cfsqltype="varchar");
				writeOutput(" WHERE BlogId = ");
				cfqueryparam(value="1", cfsqltype="integer");
			}
		}
		blogId = getData[1];
		return blogId;
	}

	// //************************************************************************************************************
	// 		Templates
	// //**************************************************************************************************************

	function getCoreOutputTemplatePath(any templateName="") dbtype="hql" {
		if (templateName neq "") {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					CoreOutputTemplatePath as CoreOutputTemplatePath
					)
					FROM
					CoreOutputTemplate as CoreOutputTemplate
					WHERE
					CoreOutputTemplateName = ");
				cfqueryparam(cfsqltype="cf_sql_varchar", value=arguments.templateName);
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			return Data;
		} else {
			return "Error: template not passed in.";
		}
	}

	public string function makeCollectionLink(required numeric pageCollectionId) output="false" hint="Generates the link for a Page Collection's own URL - or, for a cross-link Collection (ExternalUrl set), that external URL directly, unmodified. Otherwise same shape as makeCategoryLink/makeTagLink - builds from instance.blogUrl (which already includes /index.cfm), only stripped via makeRewriteRuleSafeLink() when a rewrite rule is actually in place, rather than a naive baseUrl concatenation that breaks whenever no rewrite rule exists." {
		var collectionLink = "";
		var Data = [];
		if (not structKeyExists(variables, "collectionAliasCache")) {
			variables.collectionAliasCache = structNew();
		}
		if (structKeyExists(variables.collectionAliasCache, arguments.pageCollectionId)) {
			return variables.collectionAliasCache[arguments.pageCollectionId];
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map ( CollectionAlias as CollectionAlias, ExternalUrl as ExternalUrl )
				FROM PageCollection as PageCollection
				WHERE 0=0
				AND PageCollectionId = ");
			cfqueryparam(cfsqltype="cf_sql_integer", value=arguments.pageCollectionId, maxlength="35");
			writeOutput(" AND PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data) and len(Data[1]["ExternalUrl"])) {
			// A cross-link Collection's link IS the external URL, unmodified - not run through makeRewriteRuleSafeLink, which only makes sense for this site's own internal links.
			variables.collectionAliasCache[arguments.pageCollectionId] = Data[1]["ExternalUrl"];
			return variables.collectionAliasCache[arguments.pageCollectionId];
		}
		if (arrayLen(Data)) {
			collectionLink = instance.blogUrl & '/' & Data[1]["CollectionAlias"];
		} else {
			collectionLink = instance.blogUrl;
		}
		variables.collectionAliasCache[arguments.pageCollectionId] = makeRewriteRuleSafeLink(collectionLink);
		return variables.collectionAliasCache[arguments.pageCollectionId];
	}

	public struct function getProperties() output="false" {
		return duplicate(instance);
	}

	public any function getProperty(required string property) output="false" {
		if (not structKeyExists(instance,arguments.property)) {
			variables.utils.throw("#arguments.property# is not a valid property.");
		}
		return instance[arguments.property];
	}

	// ********************************************************************************************************
	// 	Directives
	// *********************************************************************************************************

	public string function getGalaxieBlogDirectives() output="false" hint="Get a list of the Galaxie Blog Directives" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var directiveList = "";
		// Galaxie Blog Directives.
		directiveList = "postData,attachScript,cfincludeTemplate,galaxieScene,titleMetaTagValue,descriptionMetaTagValue,socialMediaDescMetaTagValue,facebookImageMetaTagValue,twitterImageMetaTagValue,videoPosterImageUrl,smallVideoSourceUrl,mediumVideoSourceUrl,largeVideoSourceUrl,videoCaptionsUrl,videoWidthMetaData,videoHeightMetaData,youTubeUrl,vimeoVideoId";
		// Return it
		return directiveList;
	}

	// ********************************************************************************************************
	// 	Ini Settings
	// *********************************************************************************************************

	public void function setProperty(required string property, required string value) output="false" {
		// roles="admin"
		instance[arguments.property] = arguments.value;
		setProfileString(variables.cfgFile, instance.name, arguments.property, arguments.value);
	}

	// ********************************************************************************************************
	// 	Version Database Upgrades
	// *********************************************************************************************************

	public void function updateDb(required string tablesToPopulate, required boolean updateRecords, boolean resetTables="false" hint="Setting this to true will delete data from the tables and reseed the index. Only use in development. This only works with SQL Server. I may use ORM's truncate statement if this causes any issues.", boolean debug="false") output="false" {
		// roles="admin"
		// This is consumed when updating the blog version.
		if (isDefined("debug") and debug) {
			writeOutput("invoking the updateDatabaseAfterVersionUpgrade function.<br/>");
		}
		dir = application.rootDirectoryPath & "/installer/dataFiles/";
		// Let's insert the data. First we need to populate the database.
		// ******************************************************************************************
		// Populate the blog table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'Blog' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM Blog;
					DBCC CHECKIDENT ('[Blog]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getBlog.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfquery(name="getData", dbtype="hql", ormoptions={maxresults=1}) {
				writeOutput(" SELECT BlogId FROM Blog ");
			}
			if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
			// cfdump var="#getData#"
			// Get the blog url from the ini file
			thisBlogUrl = getProfileString(application.blogIniPath, "default", "blogUrl");
			// Get the blog title from the ini file
			thisBlogTitle = getProfileString(application.blogIniPath, "default", "blogTitle");
			// Save the records into the table.
			transaction {
				if (arrayLen(getData) eq 0) {
					BlogDbObj = EntityNew("Blog");
				} else {
					BlogDbObj = EntityLoadByPk("Blog", getData[1]);
				}
				// Only update records when the updateRecords flag is set or there are no existing records
				if (not arrayLen(getData) or updateRecords) {
					// Set blog meta data
					cfloop(query="Data", endrow="1") {
						// Make the name unique.
						BlogDbObj.setBlogName('GalaxieBlog4_' & BlogDbObj.getBlogId());
						BlogDbObj.setBlogTitle(thisBlogTitle);
						BlogDbObj.setBlogDescription(blogDescription);
						BlogDbObj.setBlogUrl(thisBlogUrl);
						// This is an optional field.
						BlogDbObj.setBlogMetaKeywords('');
						// Parent site (optional)
						BlogDbObj.setBlogParentSiteName('');
						BlogDbObj.setBlogParentSiteUrl('');
						// Time zone
						BlogDbObj.setBlogTimeZone('');
						BlogDbObj.setBlogServerTimeZoneOffset(0);
						// DSN (this is also saved in the ini file)
						BlogDbObj.setBlogDsn(dsn);
						// Mail server settings
						BlogDbObj.setBlogMailServer('');
						BlogDbObj.setBlogMailServerUserName('');
						BlogDbObj.setBlogMailServerPassword('');
						BlogDbObj.setBlogEmailFailToAddress('');
						BlogDbObj.setBlogEmail('');
						// Encryption
						BlogDbObj.setSaltAlgorithm('AES');
						BlogDbObj.setSaltAlgorithmSize('256');
						BlogDbObj.setHashAlgorithm('SHA-512');
						BlogDbObj.setServiceKeyEncryptionPhrase(generateRandomPhrase());
						BlogDbObj.setBlogVersionName(version);
						BlogDbObj.setBlogVersionName(versionName);
						// Installed
						BlogDbObj.setBlogInstalled(true);
						// Date
						BlogDbObj.setDate(now());
						// Save it
						EntitySave(BlogDbObj);
					}
				}
			}
			// 2026-09-26: same stale-app-scope-singleton bug already found and fixed in
			// ProxyController.cfc's saveBlogSettings()/saveBlogOptions() - this function (used at install time and
			// on a version update, per the updateRecords flag above) loads and saves its own separate Blog entity
			// instance too, distinct from application.BlogDbObj. On a version update specifically, this matters:
			// without this refresh, any code checking application.BlogDbObj right after an update runs (in the same
			// request, or the same long-lived admin session before the next app reinit) would see pre-update values,
			// as if the update had silently done nothing. Only refresh when this block actually ran a save, matching
			// the same updateRecords/arrayLen(getData) gate used above.
			blogId = BlogDbObj.getBlogId();
			if (not arrayLen(getData) or updateRecords) {
				application.BlogDbObj = EntityLoadByPk("Blog", blogId);
			}
		}
		if (isDefined("debug") and debug) {
			writeOutput("Blog Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the blog option table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'BlogOption' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM BlogOption;
					DBCC CHECKIDENT ('[BlogOption]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getBlogOption.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			// Get the useSsl var from the ini file
			thisUseSsl = getProfileString(application.blogIniPath, "default", "useSsl");
			cfquery(name="getData", dbtype="hql", ormoptions={maxresults=1}) {
				writeOutput(" SELECT BlogOptionId FROM BlogOption ");
			}
			if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
			// Save the records into the table.
			transaction {
				if (arrayLen(getData) eq 0) {
					OptionDbObj = EntityNew("BlogOption");
				} else {
					OptionDbObj = EntityLoadByPk("BlogOption", getData[1]);
				}
				// Only update records when the updateRecords flag is set or there are no existing records
				if (not arrayLen(getData) or updateRecords) {
					// Set blog meta data
					cfloop(query="Data", endrow="1") {
						OptionDbObj.setUseSsl(thisUseSsl);
						OptionDbObj.setDeferScriptsAndCss(deferScriptsAndCss);
						OptionDbObj.setMinimizeCode(minimizeCode);
						// Set disable cache to be true when installing
						OptionDbObj.setDisableCache(true);
						OptionDbObj.setKendoCommercial(kendoCommercial);
						OptionDbObj.setIncludeDisqus(includeDisqus);
						OptionDbObj.setIncludeGsap(includeGsap);
						// These are strings coming from textboxes.
						OptionDbObj.setJQueryCDNPath(jQueryCDNPath);
						OptionDbObj.setKendoFolderPath(kendoFolderPath);
						OptionDbObj.setAddThisApiKey(addThisApiKey);
						OptionDbObj.setAddThisToolboxString(addThisToolboxString);
						OptionDbObj.setAddThisApiKey(addThisApiKey);
						OptionDbObj.setDisqusBlogIdentifier(disqusBlogIdentifier);
						OptionDbObj.setDisqusApiKey(disqusApiKey);
						OptionDbObj.setDisqusApiSecret(disqusApiSecret);
						OptionDbObj.setDisqusAuthTokenKey(disqusAuthTokenKey);
						OptionDbObj.setDisqusAuthUrl(disqusAuthUrl);
						OptionDbObj.setDisqusAuthTokenUrl(disqusAuthTokenUrl);
						OptionDbObj.setDate(now());
						// Save it
						EntitySave(OptionDbObj);
					}
				}
			}
			// 2026-09-26: same stale-app-scope-singleton bug fixed just above for the Blog block (see that
			// comment) - refresh application.BlogOptionDbObj too, only when this block actually ran a save.
			blogOptionId = OptionDbObj.getBlogOptionId();
			if (not arrayLen(getData) or updateRecords) {
				application.BlogOptionDbObj = EntityLoadByPk("BlogOption", blogOptionId);
			}
		}
		if (isDefined("debug") and debug) {
			writeOutput("Blog Option Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the capability table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'Capability' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM Capability;
					DBCC CHECKIDENT ('[Capability]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getCapability.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				transaction {
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT CapabilityId FROM Capability WHERE CapabilityName = ");
						cfqueryparam(value=capabilityName, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					// Save the records into the table.
					if (arrayLen(getData) eq 0) {
						CapabilityDbObj = EntityNew("Capability");
					} else {
						CapabilityDbObj = EntityLoadByPk("Capability", getData[1]);
					}
					// Only update records when the updateRecords flag is set or there are no existing records
					if (not arrayLen(getData) or updateRecords) {
						// Set the values.
						// Remove this when using multiple blogs:
						// cfset CapabilityDbObj.setBlogRef(BlogDbObj)
						CapabilityDbObj.setCapabilityUuid(capabilityUuid);
						CapabilityDbObj.setCapabilityName(capabilityName);
						CapabilityDbObj.setCapabilityUiLabel(capabilityUiLabel);
						CapabilityDbObj.setCapabilityDescription(capabilityDescription);
						CapabilityDbObj.setDate(now());
						// Save it
						EntitySave(CapabilityDbObj);
					}
				}
			}
			CapabilityId = CapabilityDbObj.getCapabilityId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Capability Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Font table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'Font' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM Font;
					DBCC CHECKIDENT ('[Font]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getFont.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			// Save the records into the table.
			transaction {
				cfloop(query="Data") {
					// The alias makes Hibernate 6 (BoxLang) read Font as the property, not the entity (2026-12-10).
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT f.FontId FROM Font f WHERE f.FontName = ");
						cfqueryparam(value=font, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						FontDbObj = EntityNew("Font");
					} else {
						FontDbObj = EntityLoadByPk("Font", getData[1]);
					}
					// Only update records when the updateRecords flag is set or there are no existing records
					if (not arrayLen(getData) or updateRecords) {
						// Set the values.
						FontDbObj.setFontName(Font);
						FontDbObj.setFontWeight(fontWeight);
						FontDbObj.setItalic(italic);
						FontDbObj.setFontType(fontType);
						FontDbObj.setFileName(fileName);
						FontDbObj.setWebSafeFont(webSafeFont);
						FontDbObj.setWebSafeFallback(webSafeFallback);
						FontDbObj.setGoogleFont(googleFont);
						FontDbObj.setSelfHosted(selfHosted);
						FontDbObj.setWoff(woff);
						FontDbObj.setWoff2(woff2);
						FontDbObj.setUseFont(useFont);
						FontDbObj.setDate(now());
						// Save it
						EntitySave(FontDbObj);
					}
				}
			}
			FontId = FontDbObj.getFontId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Font Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Kendo Theme table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'KendoTheme' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM KendoTheme;
					DBCC CHECKIDENT ('[KendoTheme]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getKendoTheme.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					// The alias makes Hibernate 6 (BoxLang) read KendoTheme as the property, not the entity (2026-12-10).
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT kt.KendoThemeId FROM KendoTheme kt WHERE kt.KendoThemeName = ");
						cfqueryparam(value=kendoTheme, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						KendoThemeDbObj = EntityNew("KendoTheme");
					} else {
						KendoThemeDbObj = EntityLoadByPk("KendoTheme", getData[1]);
					}
					// Only update records when the updateRecords flag is set or there are no existing records
					if (not arrayLen(getData) or updateRecords) {
						// Set the values.
						KendoThemeDbObj.setKendoThemeName(kendoTheme);
						KendoThemeDbObj.setKendoCommonCssFileLocation(kendoCommonCssFileLocation);
						KendoThemeDbObj.setKendoThemeCssFileLocation(kendoThemeCssFileLocation);
						KendoThemeDbObj.setKendoThemeMobileCssFileLocation(kendoThemeMobileCssFileLocation);
						KendoThemeDbObj.setDarkTheme(darkTheme);
						KendoThemeDbObj.setDate(now());
						// Save it
						EntitySave(KendoThemeDbObj);
					}
				}
			}
			KendoThemeId = KendoThemeDbObj.getKendoThemeId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Kendo Theme Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Map Provider table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'MapProvider' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM MapProvider;
					DBCC CHECKIDENT ('[MapProvider]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getMapProvider.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					// The alias makes Hibernate 6 (BoxLang) read MapProvider as the property, not the entity (2026-12-10).
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT mp.MapProviderId FROM MapProvider mp WHERE mp.MapProviderName = ");
						cfqueryparam(value=mapProvider, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						MapProviderDbObj = EntityNew("MapProvider");
					} else {
						MapProviderDbObj = EntityLoadByPk("MapProvider", getData[1]);
					}
					// Set the values. We don't need to worry about updating existing records here
					MapProviderDbObj.setMapProviderName(mapProvider);
					MapProviderDbObj.setDate(now());
					// Save it
					EntitySave(MapProviderDbObj);
				}
			}
			mapProviderId = MapProviderDbObj.getMapProviderId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Map Provider Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Map Type table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'MapType' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM MapType;
					DBCC CHECKIDENT ('[MapType]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getMapType.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					// The alias makes Hibernate 6 (BoxLang) read MapType as the property, not the entity (2026-12-10).
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT mt.MapTypeId FROM MapType mt WHERE mt.MapTypeName = ");
						cfqueryparam(value=mapType, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						MapTypeDbObj = EntityNew("MapType");
					} else {
						MapTypeDbObj = EntityLoadByPk("MapType", getData[1]);
					}
					// Load the MapProvider object
					MapProviderObj = entityLoad("MapProvider", { MapProviderName = mapProvider }, "true" );
					// Set the values.
					MapTypeDbObj.setMapTypeName(mapType);
					// MapProviderRef is a plain int column, not a many-to-one relation - pass the id, not the object (same as installer/insertData.cfm)
					MapTypeDbObj.setMapProviderRef(MapProviderObj.getMapProviderId());
					MapTypeDbObj.setDate(now());
					// Save it
					EntitySave(MapTypeDbObj);
				}
			}
			mapTypeId = MapTypeDbObj.getMapTypeId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Map Type Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Media Type table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'MediaType' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM MediaType;
					DBCC CHECKIDENT ('[MediaType]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getMediaType.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					// The alias makes Hibernate 6 (BoxLang) read MediaType as the property, not the entity (2026-12-10).
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT mdt.MediaTypeId FROM MediaType mdt WHERE mdt.MediaTypeName = ");
						cfqueryparam(value=mediaType, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						MediaTypeDbObj = EntityNew("MediaType");
					} else {
						MediaTypeDbObj = EntityLoadByPk("MediaType", getData[1]);
					}
					// Set the values.
					MediaTypeDbObj.setMediaTypeStrId(mediaTypeStrId);
					MediaTypeDbObj.setMediaTypeName(mediaType);
					MediaTypeDbObj.setDescription(description);
					MediaTypeDbObj.setDate(now());
					// Save it
					EntitySave(MediaTypeDbObj);
				}
			}
			mediaTypeId = MediaTypeDbObj.getMediaTypeId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Media Type Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Mime Type table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'MimeType' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM MimeType;
					DBCC CHECKIDENT ('[MimeType]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getMimeType.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					// The alias makes Hibernate 6 (BoxLang) read MimeType as the property, not the entity (2026-12-10).
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT mmt.MimeTypeId FROM MimeType mmt WHERE mmt.MimeTypeName = ");
						cfqueryparam(value=mimeType, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						MimeTypeDbObj = EntityNew("MimeType");
					} else {
						MimeTypeDbObj = EntityLoadByPk("MimeType", getData[1]);
					}
					// Set the values.
					MimeTypeDbObj.setMimeTypeName(mimeType);
					MimeTypeDbObj.setExtension(extension);
					MimeTypeDbObj.setDescription(description);
					MimeTypeDbObj.setDate(now());
					// Save it
					EntitySave(MimeTypeDbObj);
				}
			}
			mimeTypeId = MimeTypeDbObj.getMimeTypeId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Mime Type Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Role table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'Role' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM Role;
					DBCC CHECKIDENT ('[Role]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getRole.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT RoleId FROM Role WHERE RoleName = ");
						cfqueryparam(value=roleName, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					if (arrayLen(getData) eq 0) {
						RoleDbObj = EntityNew("Role");
					} else {
						RoleDbObj = EntityLoadByPk("Role", getData[1]);
					}
					// Only update records when the updateRecords flag is set or there are no existing records
					if (not arrayLen(getData) or updateRecords) {
						// Set the values.
						RoleDbObj.setBlogRef(BlogDbObj);
						RoleDbObj.setRoleUuid(roleUuid);
						RoleDbObj.setRoleName(roleName);
						RoleDbObj.setDescription(description);
						RoleDbObj.setDate(now());
						// Save it
						EntitySave(RoleDbObj);
					}
				}
			}
			roleId = RoleDbObj.getRoleId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Role Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Role Capability table.
		// ********************************************************************************************
		if (tablesToPopulate eq 'RoleCapability' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM RoleCapability;
					DBCC CHECKIDENT ('[RoleCapability]', RESEED, 0);", {});
			}
			// Get the data stored in the ini file.
			fileName = "getRoleCapability.txt";
			cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=QueryObj, output="Data");
			// cfdump var="#Data#"
			cfloop(query="Data") {
				// Save the records into the table.
				transaction {
					cfquery(name="getRole", dbtype="hql") {
						writeOutput(" SELECT RoleId FROM Role
							WHERE RoleName = ");
						cfqueryparam(value=roleName, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getRole = application.emptyTextObj.fix(getRole); }
					// cfdump var="#getRole#"
					cfquery(name="getCapability", dbtype="hql") {
						writeOutput(" SELECT CapabilityId FROM Capability
							WHERE CapabilityName = ");
						cfqueryparam(value=capabilityName, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getCapability = application.emptyTextObj.fix(getCapability); }
					// cfdump var="#getCapability#"
					// Note: using cfqueryparam will not work here due to an ORM expecting an object.
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT RoleCapabilityId FROM RoleCapability as RoleCapability
							WHERE RoleCapability.CapabilityRef.CapabilityId = #getCapability[1]#
							AND RoleCapability.RoleRef.RoleId = #getRole[1]# ");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					// Load the RoleCapability object
					if (arrayLen(getData) eq 0) {
						RoleCapabilityDbObj = EntityNew("RoleCapability");
					} else {
						RoleCapabilityDbObj = EntityLoadByPk("RoleCapability", getData[1]);
					}
					// Load the RoleDb Object
					RoleDbObj = entityLoad("Role", { RoleName = trim(roleName) }, "true" );
					// cfdump var="#RoleDbObj#"
					// And load the Capability object
					CapabilityDbObj = entityLoad("Capability", { CapabilityName = capabilityName }, "true" );
					// cfdump var="#CapabilityDbObj#"
					// Only update records when the updateRecords flag is set or there are no existing records
					if (not arrayLen(getData) or updateRecords) {
						// Set the values.
						RoleCapabilityDbObj.setBlogRef(BlogDbObj);
						RoleCapabilityDbObj.setRoleRef(RoleDbObj);
						RoleCapabilityDbObj.setCapabilityRef(CapabilityDbObj);
						RoleCapabilityDbObj.setDate(now());
						// Save it
						EntitySave(RoleCapabilityDbObj);
					}
				}
			}
			roleCapabilityId = RoleCapabilityDbObj.getRoleCapabilityId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Role Capability Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the Theme and Theme Setting tables at the same time. This one is tricky...
		// ********************************************************************************************
		if (tablesToPopulate eq 'Theme' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM Theme;
					DBCC CHECKIDENT ('[Theme]', RESEED, 0);
					DELETE FROM ThemeSetting;
					DBCC CHECKIDENT ('[ThemeSetting]', RESEED, 0);", {});
			}
			// Get the theme data stored in the ini file.
			themeFileName = "getTheme.txt";
			cffile(action="read", file="#dir##themeFileName#", variable="ThemeQueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=ThemeQueryObj, output="ThemeData");
			// cfdump var="#ThemeData#"
			// Now get the theme setting data stored in the ini file.
			themeSettingFileName = "getThemeSetting.txt";
			cffile(action="read", file="#dir##themeSettingFileName#", variable="ThemeSettingQueryObj");
			// Convert the wddx to a ColdFusion query object
			cfwddx(action="wddx2cfml", input=ThemeSettingQueryObj, output="ThemeSettingData");
			// cfdump var="#ThemeSettingData#"
			// The Theme and ThemeSetting must have the same number of records. We can use the Theme query object to drive the query.
			cfloop(query="ThemeData") {
				// Save the records into the table.
				transaction {
					// We are querying the query here in order to get the right theme setting by the theme.
					getThemeSettingByTheme = queryExecute("SELECT * FROM ThemeSettingData WHERE ThemeName = :themeName", { themeName = { value = themeName, cfsqltype = "varchar" } }, { dbtype = "query" });
					// cfdump var="#getThemeSettingByTheme#" label="getThemeSettingByTheme"
					// Get the new fontId's from the current database. We used an ORDER on the data files and the orignal ID is not going to be the new Id.
					// Get the new menu FontId from the current database
					// The alias makes Hibernate 6 (BoxLang) read Font as the property, not the entity (2026-12-10).
					cfquery(name="getMenuFontId", dbtype="hql") {
						writeOutput(" SELECT f.FontId FROM Font f
							WHERE f.FontName = ");
						cfqueryparam(value=getThemeSettingByTheme.MenuFont, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getMenuFontId = application.emptyTextObj.fix(getMenuFontId); }
					// Get the new blog name FontId from the current database
					// The alias makes Hibernate 6 (BoxLang) read Font as the property, not the entity (2026-12-10).
					cfquery(name="getBlogNameFontId", dbtype="hql") {
						writeOutput(" SELECT f.FontId FROM Font f
							WHERE f.FontName = ");
						cfqueryparam(value=getThemeSettingByTheme.BlogNameFont, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getBlogNameFontId = application.emptyTextObj.fix(getBlogNameFontId); }
					// Try to get the themeId.
					cfquery(name="getThemeId", dbtype="hql") {
						writeOutput(" SELECT ThemeId FROM Theme
							WHERE ThemeName = ");
						cfqueryparam(value=themeName, cfsqltype="varchar");
					}
					if (application.oracleEmptyText ?: false) { getThemeId = application.emptyTextObj.fix(getThemeId); }
					// Instantiate the ThemeObj
					if (arrayLen(getThemeId) eq 0) {
						// Load the Theme obj
						ThemeDbObj = EntityNew("Theme");
						// Load the theme setting entity
						ThemeSettingDbObj = EntityNew("ThemeSetting");
					} else {
						ThemeDbObj = EntityLoadByPk("Theme", getThemeId[1]);
						// The indexes should be the same between both tables
						ThemeSettingDbObj = EntityLoadByPk("ThemeSetting", getThemeId[1]);
					}
					// Load the blog object if we are only populating the theme oriented tables
					if (tablesToPopulate eq 'Theme') {
						BlogDbObj = entityLoadByPk("Blog", 1);
					}
					// Populate the Theme table
					// Load the Kendo Theme object
					KendoThemeDbObj = entityLoad("KendoTheme", { KendoThemeName = kendoTheme }, "true" );
					// Only update records when the updateRecords flag is set or there are no existing records. Note: the query name here is getThemeId.
					if (not arrayLen(getThemeId) or updateRecords) {
						// Set the values.
						ThemeDbObj.setBlogRef(BlogDbObj);
						ThemeDbObj.setKendoThemeRef(KendoThemeDbObj);
						// Save the theme setting.
						ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj);
						ThemeDbObj.setThemeAlias(themeAlias);
						ThemeDbObj.setThemeGenre(themeGenre);
						// Always set the selected theme to false.
						ThemeDbObj.setSelectedTheme(0);
						// And set UseTheme to true
						ThemeDbObj.setUseTheme(1);
						ThemeDbObj.setThemeName(themeName);
						ThemeDbObj.setDarkTheme(darkTheme);
						ThemeDbObj.setDate(now());
						// Now set the values for the Theme Setting table.
						// Load the Font object
						FontDbObj = entityLoad("Font", { FontName = getThemeSettingByTheme.BodyFont }, "true" );
						// Set the values.
						ThemeSettingDbObj.setFontRef(FontDbObj);
						ThemeSettingDbObj.setFontSize(getThemeSettingByTheme.FontSize);
						ThemeSettingDbObj.setFontSizeMobile(getThemeSettingByTheme.FontSizeMobile);
						ThemeSettingDbObj.setBreakpoint(getThemeSettingByTheme.Breakpoint);
						ThemeSettingDbObj.setContentWidth(getThemeSettingByTheme.ContentWidth);
						ThemeSettingDbObj.setMainContainerWidth(getThemeSettingByTheme.MainContainerWidth);
						ThemeSettingDbObj.setSideBarContainerWidth(getThemeSettingByTheme.SideBarContainerWidth);
						ThemeSettingDbObj.setBlogBackgroundImage(getThemeSettingByTheme.BlogBackgroundImage);
						ThemeSettingDbObj.setBlogBackgroundImageMobile(getThemeSettingByTheme.BlogBackgroundImageMobile);
						ThemeSettingDbObj.setIncludeBackgroundImages(getThemeSettingByTheme.IncludeBackgroundImages);
						ThemeSettingDbObj.setBlogBackgroundImageRepeat(getThemeSettingByTheme.BlogBackgroundImageRepeat);
						ThemeSettingDbObj.setBlogBackgroundImagePosition(getThemeSettingByTheme.BlogBackgroundImagePosition);
						ThemeSettingDbObj.setBlogBackgroundColor(getThemeSettingByTheme.BlogBackgroundColor);
						ThemeSettingDbObj.setStretchHeaderAcrossPage(getThemeSettingByTheme.StretchHeaderAcrossPage);
						ThemeSettingDbObj.setHeaderBackgroundImage(getThemeSettingByTheme.HeaderBackgroundImage);
						if (arraylen(getMenuFontId)) {
							ThemeSettingDbObj.setMenuFontRef(getMenuFontId[1]);
						}
						ThemeSettingDbObj.setCoverKendoMenuWithMenuBackgroundImage(getThemeSettingByTheme.CoverKendoMenuWithMenuBackgroundImage);
						ThemeSettingDbObj.setLogoImageMobile(getThemeSettingByTheme.LogoImageMobile);
						ThemeSettingDbObj.setLogoMobileWidth(getThemeSettingByTheme.LogoMobileWidth);
						ThemeSettingDbObj.setLogoImage(getThemeSettingByTheme.LogoImage);
						ThemeSettingDbObj.setLogoPaddingTop(getThemeSettingByTheme.LogoPaddingTop);
						ThemeSettingDbObj.setLogoPaddingRight(getThemeSettingByTheme.LogoPaddingRight);
						ThemeSettingDbObj.setLogoPaddingLeft(getThemeSettingByTheme.LogoPaddingLeft);
						ThemeSettingDbObj.setLogoPaddingBottom(getThemeSettingByTheme.LogoPaddingBottom);
						ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(getThemeSettingByTheme.DefaultLogoImageForSocialMediaShare);
						ThemeSettingDbObj.setBlogNameTextColor(getThemeSettingByTheme.BlogNameTextColor);
						if (arrayLen(getBlogNameFontId)) {
							ThemeSettingDbObj.setBlogNameFontRef(getBlogNameFontId[1]);
							// This field does not require an object
						}
						ThemeSettingDbObj.setBlogNameFontSize(getThemeSettingByTheme.BlogNameFontSize);
						ThemeSettingDbObj.setBlogNameFontSizeMobile(getThemeSettingByTheme.BlogNameFontSizeMobile);
						ThemeSettingDbObj.setHeaderBackgroundColor(getThemeSettingByTheme.HeaderBackgroundColor);
						ThemeSettingDbObj.setMenuBackgroundImage(getThemeSettingByTheme.MenuBackgroundImage);
						ThemeSettingDbObj.setAlignBlogMenuWithBlogContent(getThemeSettingByTheme.AlignBlogMenuWithBlogContent);
						ThemeSettingDbObj.setTopMenuAlign(getThemeSettingByTheme.TopMenuAlign);
						ThemeSettingDbObj.setFooterImage(getThemeSettingByTheme.FooterImage);
						// For distribution, set the WebPImagesIncluded to false otherwise they will have to upload webp versions of any new background images. I'll add a better interface to handle this in the next version.
						ThemeSettingDbObj.setWebPImagesIncluded(false);
						ThemeSettingDbObj.setDate(now());
						// Save the theme setting
						EntitySave(ThemeSettingDbObj);
						// Save the theme
						EntitySave(ThemeDbObj);
					}
				}
			}
			themeId = ThemeDbObj.getThemeId();
			themeSettingId = ThemeSettingDbObj.getThemeSettingId();
		}
		if (isDefined("debug") and debug) {
			writeOutput("Theme Setting Table succesfully populated.<br/>");
		}
		// ******************************************************************************************
		// Populate the User table using the form values sent in
		// ********************************************************************************************
		if (tablesToPopulate eq 'User' or tablesToPopulate eq 'all') {
			if (resetTables) {
				reset = queryExecute("DELETE FROM UserRole;
					DBCC CHECKIDENT ('[UserRole]', RESEED, 0);
					DELETE FROM Users;
					DBCC CHECKIDENT ('[Users]', RESEED, 0);", {});
			}
			// Get the data from the .ini file
			firstName = getProfileString(application.blogIniPath, "default", "firstName");
			lastName = getProfileString(application.blogIniPath, "default", "lastName");
			profileDisplayName = getProfileString(application.blogIniPath, "default", "profileDisplayName");
			email = getProfileString(application.blogIniPath, "default", "email");
			website = getProfileString(application.blogIniPath, "default", "website");
			userName = getProfileString(application.blogIniPath, "default", "userName");
			password = getProfileString(application.blogIniPath, "default", "password");
			securityAnswer1 = getProfileString(application.blogIniPath, "default", "securityAnswer1");
			securityAnswer2 = getProfileString(application.blogIniPath, "default", "securityAnswer2");
			securityAnswer3 = getProfileString(application.blogIniPath, "default", "securityAnswer3");
			// This is a local function
			salt = this.users.generateSalt();
			uuid = createUUID();
			if (isDefined("debug") and debug) {
				writeOutput("Captured profile information.<br/>");
			}
			// Use a transaction
			transaction {
				// ******************** Save the user ********************
				// Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value.
				BlogDbObj = entityLoadByPk("Blog", 1);
				cfquery(name="getUserId", dbtype="hql") {
					writeOutput(" SELECT new Map (
						UserId as UserId
						)
						FROM Users
						WHERE UserName = ");
					cfqueryparam(value=userName);
					writeOutput(" AND Active = ");
					cfqueryparam(cfsqltype="cf_sql_bit", value="1");
				}
				if (application.oracleEmptyText ?: false) { getUserId = application.emptyTextObj.fix(getUserId); }
				// cfdump var="#getUserId#" label="getUserId"
				// Load the entity.
				if (arrayLen(getUserId)) {
					userId = getUserId[1]["UserId"];
					// Load the entity by the username
					UserDbObj = entityLoadByPk("Users", userId);
				} else {
					// Create a new entity
					UserDbObj = entityNew("Users");
				}
				// Only update records when the updateRecords flag is set or there are no existing records
				if (not arrayLen(getUserId) or updateRecords) {
					// Use the entity objects to set the data.
					UserDbObj.setBlogRef(BlogDbObj);
					// Create the UUID for new records.
					if (not arrayLen(getUserId)) {
						UserDbObj.setUserToken(uuid);
					}
					UserDbObj.setFirstName(firstName);
					UserDbObj.setLastName(lastName);
					UserDbObj.setDisplayName(profileDisplayName);
					UserDbObj.setFullName("#firstName# #lastName#");
					UserDbObj.setEmail(email);
					UserDbObj.setWebsite(website);
					UserDbObj.setUserName(userName);
					UserDbObj.setPassword(#hash(salt & password, "SHA-512")#);
					UserDbObj.setSalt(salt);
					if (len(securityAnswer1) and len(securityAnswer2) and len(securityAnswer3)) {
						UserDbObj.setSecurityAnswer1(securityAnswer1);
						UserDbObj.setSecurityAnswer2(securityAnswer2);
						UserDbObj.setSecurityAnswer3(securityAnswer3);
					}
					UserDbObj.setChangePasswordOnLogin(false);
					UserDbObj.setLastLogin(javaCast("null", ""));
					// No date yet: null. BoxLang's ORM can't store "" in a date column (2026-11-01).
					UserDbObj.setActive(true);
					UserDbObj.setDate(now());
				}
				if (isDefined("debug") and debug) {
					writeOutput("User Table succesfully populated.<br/>");
				}
				// ******************** Save the user role ********************
				// When inserting the original data, always load the administrator role
				RoleDbObj = entityLoad("Role", { RoleName = 'Administrator' }, "true" );
				if (arrayLen(getUserId)) {
					UserRoleDbObj = entityLoadByPK("UserRole", 1);
				} else {
					// cfif arrayLen(getUserId)
					// Create a new entity
					UserRoleDbObj = entityNew("UserRole");
				}
				// cfif arrayLen(getUserId)
				UserRoleDbObj.setBlogRef(BlogDbObj);
				UserRoleDbObj.setRoleRef(RoleDbObj);
				UserRoleDbObj.setUserRef(UserDbObj);
				UserRoleDbObj.setDate(now());
				// Save the entities in reverse order that they were instantiated
				EntitySave(UserRoleDbObj);
				EntitySave(RoleDbObj);
				EntitySave(UserDbObj);
			}
			// Mark the blog as installed in the ini file
			setProfileString(application.blogIniPath, "default", "installed", true);
		}
		if (isDefined("debug") and debug) {
			writeOutput("Completed installation.<br/>");
		}
	}

	// ********************************************************************************************************
	// 	Formatting
	// *********************************************************************************************************

	string function XHTMLParagraphFormat(required string strTextBlock) output="false" {
		return REReplace("<p>" & arguments.strTextBlock & "</p>", "\r+\n\r+\n", "</p><p>", "ALL");
	}

	// ******************************************************************************************************
	// Helper functions
	// ********************************************************************************************************

	// Gets the client IP address. See https://www.gregoryalexander.com/blog/2025/4/5/getting-the-clients-ip-address-using-lucee-and-coldfusion for more information
	string function getIpAddress() output="false" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var httpHeaders = "";
		var ipAddress = "";
		// Get the HTTP Headers
		// Inside a cfthread (eg. a plugin adding a comment in the background) Adobe ColdFusion has no request to read: no headers then,
		// and cgi.remote_addr below.
		try {
			httpHeaders = getHTTPRequestData()["headers"];
		} catch (any requestError) {
			httpHeaders = {};
		}
		// If you already know what key you want, and that your server supports the the key, you can skip this step and use:
		// cfset ipAddress = getHTTPRequestData()["headers"]["x-forwarded-for"] replace x-forwarded-for with your own desired key.
		// Determine if the x-forwarded-for key exists.
		if (structKeyExists(httpHeaders,"x-forwarded-for")) {
			// The x-forwarded-for is by far the most common header to get the IP. However, it still may not exist, espcially on Windows based servers!
			ipAddress = httpHeaders["x-forwarded-for"];
		} else if (structKeyExists(httpHeaders,"x-real-ip")) {
			// The x-real-ip is used when load balancing or on nginx servers
			ipAddress = httpHeaders["x-real-ip"];
			// This is a proprietary cloudfare header. From what I read, CloudFlare will still configure the x-forwarded-for along with this key and some have complained that the cf-connecting key is only available with a upgraded premium plan
		} else if (structKeyExists(httpHeaders,"cf-connecting-ip")) {
			ipAddress = httpHeaders["cf-connecting-ip"];
			// This is a proprietary fastly header
		} else if (structKeyExists(httpHeaders,"fastly-client-ip")) {
			ipAddress = httpHeaders["fastly-client-ip"];
		} else {
			ipAddress = CGI.Remote_Addr;
		}
		// The headers are sent by the client, so they can hold anything: a list of addresses (x-forwarded-for has one address for each proxy, the visitor is the first), or text that a scanner made up. The ip address column is short, and a value that does not fit made saving the visitor fail. Use the first address, and only when it looks like an ip address, otherwise use the address of the connection.
		ipAddress = trim(listFirst(ipAddress, ","));
		if (not reFind("^[0-9a-fA-F:.]{2,45}$", ipAddress) or not (find(".", ipAddress) or find(":", ipAddress))) {
			ipAddress = trim(CGI.Remote_Addr);
		}
		return ipAddress;
	}

	string function getPageUrl(boolean includePort="false") output="true" {
		// Get request object from the jsp pageContext object. BoxLang's page context has getRequestURL but not getQueryString or
		// getServerPort (2026-10-31); those come from the CGI scope there.
		PageRequestObj = getPageContext().getRequest();
		// Get the URL. This does not include the port or the query string
		pageUrl = PageRequestObj.getRequestURL().toString();
		try {
			pageQueryString = PageRequestObj.getQueryString();
		} catch (any cfcatch) {
			pageQueryString = cgi.query_string;
		}
		// Build the URL string
		if (arguments.includePort) {
			try {
				pagePort = PageRequestObj.getServerPort();
			} catch (any cfcatch) {
				pagePort = cgi.server_port;
			}
			pageUrl = pageUrl & ':' & pagePort;
		}
		// Note: the pageQueryString may be undefined when there is an index.cfm. This may throw an error if I don't use an isDefined
		if (isDefined("pageQueryString") and len(pageQueryString)) {
			pageUrl = pageUrl & '?' & pageQueryString;
		}
		// Return it
		return pageUrl;
	}

	// Identifies the visitor's browser from the User-Agent string. This replaced the ua-parser.js library. The blog only needs to know the browser (see anonymousUserDetail.cfm).
	public struct function parseBrowser(required string userAgent) output="false" hint="Identifies the browser in a User-Agent string. Returns a struct with the browser family (ie Chrome, Firefox, Safari, Edge), and the major, minor and patch version numbers. The family is 'Unknown' when the browser is not recognized." {
		var result = { "family": "Unknown", "major": "", "minor": "", "patch": "" };
		var parser = "";
		var match = "";
		var versionParts = [];
		// The parsers are checked in order and the first match wins. Browsers that are built on top of Chrome or Safari (Edge, Opera, Vivaldi, Samsung Internet...) also have Chrome and Safari in their User-Agent, so they must be checked before Chrome and Safari. The first group in the expression is the version.
		var parsers = [
			{ "regex": "Edg(?:e|A|iOS)?/([0-9.]+)", "family": "Edge" },
			{ "regex": "OPR/([0-9.]+)", "family": "Opera" },
			{ "regex": "OPiOS/([0-9.]+)", "family": "Opera" },
			{ "regex": "Opera.*Version/([0-9.]+)", "family": "Opera" },
			{ "regex": "Vivaldi/([0-9.]+)", "family": "Vivaldi" },
			{ "regex": "SamsungBrowser/([0-9.]+)", "family": "Samsung Internet" },
			{ "regex": "UCBrowser/([0-9.]+)", "family": "UC Browser" },
			{ "regex": "DuckDuckGo/([0-9.]+)", "family": "DuckDuckGo Browser" },
			{ "regex": "MiuiBrowser/([0-9.]+)", "family": "MIUI Browser" },
			{ "regex": "YaBrowser/([0-9.]+)", "family": "Yandex Browser" },
			{ "regex": "Brave/([0-9.]+)", "family": "Brave" },
			{ "regex": "Chromium/([0-9.]+)", "family": "Chromium" },
			{ "regex": "CriOS/([0-9.]+)", "family": "Chrome for iOS" },
			{ "regex": "Chrome/([0-9.]+)", "family": "Chrome" },
			{ "regex": "FxiOS/([0-9.]+)", "family": "Firefox for iOS" },
			{ "regex": "Firefox/([0-9.]+)", "family": "Firefox" },
			{ "regex": "Version/([0-9.]+).*Safari/", "family": "Safari" },
			{ "regex": "MSIE ([0-9.]+);", "family": "Internet Explorer" },
			{ "regex": "Trident/.*rv:([0-9.]+)", "family": "Internet Explorer" }
		];
		for (parser in parsers) {
			match = reFindNoCase(parser.regex, arguments.userAgent, 1, true);
			if (match.pos[1] gt 0) {
				result.family = parser.family;
				// Split the version into the major, minor and patch numbers
				if (arrayLen(match.pos) gt 1 and match.len[2] gt 0) {
					versionParts = listToArray(mid(arguments.userAgent, match.pos[2], match.len[2]), ".");
					if (arrayLen(versionParts) gte 1) {
						result.major = versionParts[1];
					}
					if (arrayLen(versionParts) gte 2) {
						result.minor = versionParts[2];
					}
					if (arrayLen(versionParts) gte 3) {
						result.patch = versionParts[3];
					}
				}
				break;
			}
		}
		return result;
	}

	// Detects if a request is coming from a known bot, spider, crawler or automated tool. This replaced the isbot.js library. Works in both Adobe ColdFusion and Lucee. This is used to set the IsBot column when visitors are logged.
	public boolean function isBot(string userAgent=trim(CGI.HTTP_USER_AGENT)) output="false" {
		// Fetch the user agent and safely default to an empty string if missing
		var testAgent = arguments.userAgent;
		var botPattern = "";
		if (len(testAgent) EQ 0) {
			return true;
			// Frequently, requests with entirely empty user agents are malicious bots
		}
		// The Cubot phone brand has 'bot' in its name and is not a bot
		testAgent = reReplaceNoCase(testAgent, "cubot", "", "all");
		// A regular expression of the common search engines, social media and SEO crawlers, and the tools that scripts and automated tests use to fetch pages. The generic crawl, spider and bot at the end catch most of the rest.
		botPattern = "(?i)(googlebot|bingbot|yandexbot|baidu|slurp|duckduckgo|ia_archiver|facebot|facebookexternalhit|twitterbot|linkedinbot|pinterestbot|ahrefsbot|semrushbot|dotbot|rogerbot|mj12bot|screaming frog|whatsapp|telegram|lighthouse|pagespeed|gtmetrix|pingdom|headless|selenium|puppeteer|playwright|phantomjs|curl|wget|python|php|libwww|go-http-client|okhttp|axios|node-fetch|java/|httpclient|postman|insomnia|scrapy|aiohttp|urllib|mechanize|feedfetcher|crawl|spider|bot)";
		// Perform a regular expression match
		if (reFind(botPattern, testAgent) GT 0) {
			return true;
		}
		return false;
	}

	// Gregory's adaption of Raymond's getActiveDays function. This returns a query object of all of the days with a blog post and it is used for the Kendo calendar.
	array function getAllActiveDates() output="false" hint="Returns query object of all of the posted dates. This will be used for the new Kendo calendar control." {
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				Post.DatePosted as DatePosted
				)
				FROM Post as Post
				WHERE 0=0
				AND Released = ");
			cfqueryparam(value="1");
			writeOutput(" AND Post.Remove <> ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND (Post.IsPage = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" OR Post.IsPage IS NULL)
				AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Return the query object.
		return data;
	}

	// From https://cflib.org/udf/listCompare
	// Compares one list against another to find the elements in the first list that don't exist in the second list.
	// v2 mod by Scott Coldwell
	//
	// @param List1:      	Full list of delimited values. (Required)
	// @param List2:      	Delimited list of values you want to compare to List1. (Required)
	// @param Delim1:      Delimiter used for List1.  Default is the comma. (Optional)
	// @param Delim2:      Delimiter used for List2.  Default is the comma. (Optional)
	// @param Delim3:      Delimiter to use for the list returned by the function.  Default is the comma. (Optional)
	// @return Returns a delimited list of values.
	// @author Rob Brooks-Bilson (rbils@amkor.com)
	// @version 2, June 25, 2009
	string function listCompare(required string list1, required string list2, string delim1=",", string delim2=",", string delim3=",") output="false" {
		var list1Array = ListToArray(arguments.List1,Delim1);
		var list2Array = ListToArray(arguments.List2,Delim2);
		// Remove the subset List2 from List1 to get the diff
		list1Array.removeAll(list2Array);
		// Return in list format
		return arrayToList(list1Array, Delim3);
	}

	public string function sanitizeString(required string str="") output="false" hint="Sanitizes the HTML from a string. This function uses Jsoup and should be used prior to inserting data into the database to sanitize a string. Note: this is a slower function so don't use it when looping through tons of strings." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var sanitizedStr = "";
		// We need to clean up the html and other special characters from the json
		// Remove non breaking spaces
		str = replaceNoCase(str, '&nbsp;', '', "all");
		// And remove other HTML...
		cfinvoke(component=application.jsoupComponentPath, method="jsoupSanitize", returnvariable="sanitizedStr") {
			cfinvokeargument(name="str", value=str);
		}
		return sanitizedStr;
	}

	// Modified function taken from http://adampresley.github.io/2009/03/19/coldfusion-random-id-generation.html
	public string function generateRandomString(numeric numCharacters="8") output="false" {
		var chars = "abcdefghijklmnopqrstuvwxyz1234567890";
		var random = createObject("java", "java.util.Random").init();
		var result = createObject("java", "java.lang.StringBuffer").init(javaCast("int", arguments.numCharacters));
		var index = 0;
		for (index = "1"; index <= arguments.numCharacters; index++) {
			result.append(chars.charAt(random.nextInt(chars.length())));
		}
		return result.toString();
	}

	// This is used for Captcha and is a Raymon Camden function
	string function makeRandomString() output="false" {
		var chars = "23456789ABCDEFGHJKMNPQRS";
		var length = randRange(4,7);
		var result = "";
		var i = "";
		var char = "";
		for(i=1; i <= length; i++) {
			char = mid(chars, randRange(1, len(chars)),1);
			result&=char;
		}
		return result;
	}

	public void function ensureListeners() output="false" hint="Adds back whatever listens to the blog's events after they were cleared (turning a plugin on or off, tests): the webhooks, the API's change log and the plugins that are on (2026-11-23). Application.cfc calls it on every request; each part checks one flag in the application scope and stops, so it costs next to nothing." {
		try {
			this.webhooks.ensureListening(this.hooks);
		} catch (any cfcatch) {
		}
		try {
			this.publicApi.ensureListening(this.hooks);
		} catch (any cfcatch) {
		}
		try {
			this.plugins.ensureLoaded(this.hooks);
			// Plugin timers, when the minute task hasn't run lately (no scheduler): a few date checks, then a background thread.
			this.plugins.runTicksIfLate();
		} catch (any cfcatch) {
		}
	}

	public void function refreshInstanceData() output="false" hint="Reads the blog's settings from application.BlogDbObj and application.BlogOptionDbObj into the instance struct, in place, so the services that hold it see the change (2026-11-23). Application.cfc calls it on every public request; Galaxie.cfc and its services are made once per start of the blog." {
		if (not structKeyExists(variables, "instance") or not isStruct(variables.instance)) {
			variables.instance = structNew();
		}
		variables.instance.ownerEmail = application.BlogDbObj.getBlogEmail();
		variables.instance.ccEmail = application.BlogDbObj.getCcEmailAddress();
		variables.instance.blogUrl = application.BlogDbObj.getblogUrl();
		// Settings.
		variables.instance.parentSiteName = application.BlogDbObj.getBlogParentSiteName();
		variables.instance.parentSiteLink = application.BlogDbObj.getBlogParentSiteUrl();
		variables.instance.blogTitle = application.BlogDbObj.getBlogTitle();
		variables.instance.blogDescription = application.BlogDbObj.getBlogDescription();
		variables.instance.blogDBType = application.BlogDbObj.getBlogDatabaseType();
		variables.instance.locale = application.BlogDbObj.getBlogLocale();
		// I am depracating this.
		variables.instance.commentsFrom = "";
		variables.instance.failTo = application.BlogDbObj.getBlogEmailFailToAddress();
		variables.instance.mailServer = application.BlogDbObj.getBlogMailServer();
		variables.instance.mailusername = application.BlogDbObj.getBlogMailServerUserName();
		variables.instance.mailpassword = application.BlogDbObj.getBlogMailServerPassword();
		// Depracated.
		variables.instance.pingurls = "";
		variables.instance.blogTimeZone = application.BlogDbObj.getBlogTimeZone();
		variables.instance.offset = application.BlogDbObj.getBlogServerTimeZoneOffset();
		// Depracated.
		variables.instance.trackbackspamlist = "";
		variables.instance.blogkeywords = application.BlogDbObj.getBlogMetaKeywords();
		// Blog option settings
		variables.instance.maxentries = application.BlogOptionDbObj.getEntriesPerBlogPage();
		variables.instance.moderate = application.BlogOptionDbObj.getBlogModerated();
		variables.instance.usecaptcha = application.BlogOptionDbObj.getUseCaptcha();
		variables.instance.allowgravatars = application.BlogOptionDbObj.getAllowGravatar();
		// Static settings
		variables.instance.usecfp = false;
		variables.instance.filebrowse = true;
		variables.instance.settings = true;
		// The following settings are depracated.
		variables.instance.imageroot = "";
		variables.instance.itunesSubtitle = "";
		variables.instance.itunesSummary = "";
		variables.instance.itunesKeywords = "";
		variables.instance.itunesAuthor = "";
		variables.instance.itunesImage = "";
		variables.instance.itunesExplicit = "";
		variables.instance.usetweetbacks = false;
		// Authentication
		variables.instance.installed = application.BlogDbObj.getBlogInstalled();
		variables.instance.saltalgorithm = application.BlogDbObj.getSaltAlgorithm();
		variables.instance.saltkeysize = application.BlogDbObj.getSaltAlgorithmSize();
		variables.instance.hashalgorithm = application.BlogDbObj.getHashAlgorithm();
		variables.instance.encryptionPhrase = application.BlogDbObj.getServiceKeyEncryptionPhrase();
		// AddThis is now depracated
		variables.instance.addThisApiKey = application.BlogOptionDbObj.getAddThisApiKey();
		if (not len(variables.instance.failTo ?: "")) {
			variables.instance.failTo = variables.instance.ownerEmail;
		}
	}

	public void function clearMemoryCaches() output="false" hint="Forgets the lookups kept in memory (2026-11-23): category, tag and collection addresses, the time zone and which posts exist." {
		structDelete(variables, "catAliasCache");
		structDelete(variables, "tagAliasCache");
		structDelete(variables, "collectionAliasCache");
		structDelete(variables, "blogTimeZoneIdCache");
		structDelete(variables, "pageTextScriptKept");
		if (structKeyExists(variables, "translationsObj")) {
			variables.translationsObj.forget();
		}
		try {
			if (structKeyExists(this, "posts")) {
				this.posts.clearMemoryCaches();
			}
		} catch (any cfcatch) {
		}
	}

	public struct function getInstanceData() output="false" hint="The blog's settings read in init (the same struct, not a copy), for the services in models/services (2026-11-22)." {
		return variables.instance;
	}
}
