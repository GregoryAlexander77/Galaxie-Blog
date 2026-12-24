component displayname="GalaxieBlog4_65" sessionmanagement="yes" clientmanagement="yes" output="false" {
	// 2026-11-21: converted from tags to script. Same settings, same functions, same order of work. OnRequestStart now calls
	// six private helpers, one for each part it used to do in one long function (setUpErrorThrottle, handleReloadRequests,
	// loadEnvironment, createServices, loadBlogSettings, detectDevice). Variables a function only uses itself are now local
	// (var); dsn, installed and the five flags below stay in the variables scope, as other functions and the installer read them.

	setting requesttimeout="60";

	// The name needs to be unique in order to have multiple blogs on the same server: blogs with the same name share the application scope. The name is made unique by adding a short hash of the folder that this file is in, so nothing needs to be edited when a second blog is installed.
	/* The date at the end, written yyyymmdd with no dashes (2026-10-20, owner's idea, replacing the old "_ormfix" counter; dashes
	broke the admin, because the sign-in cookie is named after the application and may only hold letters, numbers and _): when it
	changes, every blog starts a
	fresh application after updating, with a fresh ORM mapping of the database tables. Change it to the release date whenever a
	version adds or changes an ORM entity (a table or column under models/entities), or the uploaded site can error until
	the server restarts: the running application keeps the old mapping, and reloading it from the admin (TestUtility.cfc
	reloadOrm) needs a sign-in that may already be failing. Never set it back to an older date: that brings back the old
	application if the server still holds it. Changing it signs everyone out once. */
	this.name = "GalaxieBlog_" & left(hash(getDirectoryFromPath(getCurrentTemplatePath())), 10) & "_20261220";
	/* Which site a log line is about (2026-12-22, multi-site management step 1): every cflog and writeLog in Galaxie starts its
	text with request.galaxieLogSite, such as "[savewoodcreek.org/blog] ", because several blogs on one server write to the same
	log files and the application name (GalaxieBlog_183FC4F79D...) doesn't say which site it is. This first value is only the
	host; setLogSite() below replaces it with the blog's own address once the settings are read. */
	request.galaxieLogSite = "[" & reReplaceNoCase(cgi.server_name, "^www\.", "") & "] ";
	/* The Java heap in use as the request starts (2026-12-22, multi-site management step 2). On the first request after a start this
	is before the application and its ORM are made, so buildServices can estimate what this site added (GET /status, memory). */
	try { variables.heapRuntimeNow = createObject("java", "java.lang.Runtime").getRuntime(); request.galaxieHeapAtStart = variables.heapRuntimeNow.totalMemory() - variables.heapRuntimeNow.freeMemory(); } catch (any heapError) { request.galaxieHeapAtStart = -1; }
	// Preserve the case for database columns
	this.serialization.preserveCaseForQueryColumn = true;
	// Set the root directory. This returns the full path. Note: this will have a forward slash at the end of the string '/'
	this.rootDirectoryPath = getDirectoryFromPath( getCurrentTemplatePath() );

	// Print out some of the vars for debugging purposes. Change the first line to read output="true"
	variables.debug = false;

	// Used for testing purposes only. Setting this var to true will allow you to re-run the 7 part initial in. Note: if you want to run the entire install process, change the installed variable to an empty string in the ini file.
	variables.reinstallIni = false;
	// Reinstalls the database from the installer files. Note: this allows you to recover from a partially installed database if there are data errors, timeouts, or database issues, such as too many connections when using MySql. Open the insertData.cfm template in the installer folder to see your available recovery options. When you're done, make sure that you change this back to false!
	variables.reinstallDb = false;

	// Allows the owner to access the admin portal without the proper user credentials.
	variables.disableAuth = false;
	// Error logging: off only on a local development copy (localhost), where the full error is shown on the page instead. Everywhere else errors are saved to the Error Log, emailed, and visitors see a short message. Set it by hand only to test.
	variables.disableErrorLogging = listFindNoCase("localhost,127.0.0.1", cgi.server_name) gt 0;

	// 7 day application timeout. Be careful when you change this to a shorter timeout otherwise the variables on the admin pages won't stick
	this.applicationTimeout = createTimeSpan(7,0,0,0);
	this.sessionManagement="yes";
	// 4 hour session timeout. It can take a long time to create a post and I don't  want to force the user to reload the page
	this.sessiontimeout = createTimeSpan(0,4,0,0);
	// I had set this to false prior to version 4 as I did not want the user to type in a long comment only to have it fail if the session timeout has expired. However, with Lucee, I can't set sesison variables unless the client has signed in the admin site.
	this.setClientCookies = true;
	this.enablerobustexception = true;

	// Turn on script protection. The admin site has this disabled tho
	this.scriptProtect = "all";

	// The administrative site (the /admin/ folder) used to have its own Application.cfc that extended this one, which forced the installer to have you edit an 'extends' path that depended on where the blog was placed. The admin site's settings are now applied here, by checking where the requested template lives on disk, so the blog works in any folder with nothing to configure. The admin login logic is in adminRequestStart() below.
	if (isAdminRequest()) {
		// Authors need to be able to use scripts in their posts.
		this.scriptProtect = "none";
		// 1 hour session timeout on the admin site.
		this.sessiontimeout = createTimeSpan(0,1,0,0);
	}

	// Note: do not user mappings here. Mappings do not work with CF ORM. They are causing errors.

	/*
	Create a reference to this component so that other functions can reset the application vars without a URL.
	To reinitalize from other templates use application.applicationObj.applicationInit()
	*/
	application.applicationObj = this;

	// Set the blogIniPath in order to get the variables.
	application.blogIniPath = getBlogIniPath();

	//****************************************************************************************
	//			jSoup
	//****************************************************************************************

	// The path is worked out from this file's own folder, so it is right even while the blog is being installed, before the site URLs are set. This used to be inside an "if getInstalled()" block, but ColdFusion only reads this.javaSettings when the application starts, and a new blog's application starts before the install has finished - so on every fresh install jsoup was missing ("Class not found: org.jsoup.Jsoup" when saving the first post) until the application was restarted (found in the 4.8 install test, 2026-10-11). This is bracketed as javaSettings expects an array.
	jSoupLoadPaths = [getDirectoryFromPath(getCurrentTemplatePath()) & "lib/jSoup/jsoup-1.15.1.jar"];
	// Load Jsoup using this.javaSettings. Don't create the object until it is needed. This will be done in Jsoup.cfc
	this.javaSettings = { loadPaths = jSoupLoadPaths, loadColdFusionClassPath=true, reloadOnChange=false };

	// Enable ORM
	initOrm();

	//****************************************************************************************
	//			ORM
	//****************************************************************************************

	function initOrm() {

		// Put this in a try block as the database might not be set up when installing.
		// The datasource and the database type are read straight from the ini file in this folder. This code runs in the constructor, and Lucee also creates this component without an application (to read the settings), and the application scope that is visible then may belong to another blog on the same server.
		var ormDsn = getIniValue("dsn");
		// getDsn() also sets the dsn variable that the other functions in this component use, so it must still be called.
		getDsn();
		if (not len(ormDsn)) {
			ormDsn = getDsn();
		}
		if (len(ormDsn)) {

			this.ormEnabled = "true";
			// Get the datasource from the ini file, on Adobe ColdFusion and on Lucee. This is required as the database may not be set up yet prior to installing the blog and we need somewhere to store the name of the datasource. The datasource with this name must exist in the Lucee or ColdFusion administrator. This used to be hard coded to GalaxieDb on Lucee, which meant that every Lucee blog had to use a datasource with that name, and two blogs on one server could not have their own databases. The path to the ini file is built from the folder that this file is in (see getBlogIniPath), so it does not depend on the URL.
			this.datasource = ormDsn;
			// At this time, the dialect is always 'auto'.
			this.dialect = 'auto';
			// 2026-12-21: Oracle's ids are identity columns on Lucee (DatabaseOrmTypes.cfc), which Hibernate only makes with its Oracle 12c
			// dialect; the one it picks by itself can be the older one, which has no identity columns.
			if (getIniValue("databaseType") eq "oracle") {
				this.ormSettings.dialect = "org.hibernate.dialect.Oracle12cDialect";
				// Oracle keeps empty text as NULL: the entities it loads get their empty text back (models/OracleEmptyText.cfc).
				this.ormSettings.eventHandler = structKeyExists(server, "lucee") ? "models.OracleEmptyText" : "models.OracleEmptyTextAcf";
				if (not structKeyExists(server, "lucee")) {
					// Adobe ColdFusion's Hibernate quotes SQL keywords only when told to (CREATE TABLE COMMENT fails otherwise).
					this.ormSettings.ormConfig = this.rootDirectoryPath & "config/hibernate-oracle.cfg.xml";
				}
			}
			// 2026-12-21: Apache Derby (10.14 and later): Hibernate's Derby 10.7 dialect, which has identity columns and BOOLEAN. Adobe
			// ColdFusion's Hibernate quotes the reserved words (DATE) only when told to, as for Oracle.
			if (getIniValue("databaseType") eq "apacheDerby") {
				this.ormSettings.dialect = "org.hibernate.dialect.DerbyTenSevenDialect";
				// Lucee's ORM writes an empty CLOB to Derby as NULL: the entities get their empty text back, as on Oracle.
				if (structKeyExists(server, "lucee")) {
					this.ormSettings.eventHandler = "models.OracleEmptyText";
				}
				if (not structKeyExists(server, "lucee")) {
					this.ormSettings.ormConfig = this.rootDirectoryPath & "config/hibernate-oracle.cfg.xml";
				}
			}
			// 2026-12-21: IBM Db2 (11.5 and later): Hibernate's Db2 9.7 dialect (identity columns; booleans are SMALLINT 1 and 0).
			if (getIniValue("databaseType") eq "db2") {
				this.ormSettings.dialect = "org.hibernate.dialect.DB297Dialect";
				// Lucee's ORM leaves an empty CLOB NULL there too, as on Derby.
				if (structKeyExists(server, "lucee")) {
					this.ormSettings.eventHandler = "models.OracleEmptyText";
				}
				if (not structKeyExists(server, "lucee")) {
					this.ormSettings.ormConfig = this.rootDirectoryPath & "config/hibernate-oracle.cfg.xml";
				}
			}
			// 2026-12-21: SQLite. Hibernate has no SQLite dialect of its own: it is the public domain one by gwenn (sqlite-dialect 0.2.0,
			// for Hibernate 5.6). Adobe ColdFusion reads it from cfusion/lib; on Lucee it must be part of the ORM extension, which the
			// blog does itself (ensureSqliteDialectOnLucee).
			if (getIniValue("databaseType") eq "sqlite") {
				this.ormSettings.dialect = "org.sqlite.hibernate.dialect.SQLiteDialect";
				this.ormSettings.ormConfig = this.rootDirectoryPath & "config/hibernate-sqlite.cfg.xml";
				// Adobe ColdFusion doesn't pass that file's setting on to Hibernate, which also reads it from the Java system properties.
				if (not structKeyExists(server, "lucee") and isNull(createObject("java", "java.lang.System").getProperty("hibernate.hbm2ddl.jdbc_metadata_extraction_strategy"))) {
					createObject("java", "java.lang.System").setProperty("hibernate.hbm2ddl.jdbc_metadata_extraction_strategy", "individually");
				}
				if (structKeyExists(server, "lucee")) {
					ensureSqliteDialectOnLucee();
				}
			}
			// Allow ColdFusion to update and create the tables when they do not already exist. Use none *only* if you are migrating between ColdFusion and Lucee
			this.ormSettings.dbcreate = "update"; // update
			// Seven of the entities (Post, Comment, etc.) have long text columns, which each database vendor declares differently (varchar(max), longtext, clob...). Set them to the type of the database that was chosen when the blog was installed. This must happen before ORM reads the entities.
			applyDatabaseOrmTypes();
			// Set a pointer to the cfc directory. This is a file system path (not built from the blog's URL) so the blog can be installed in the root or in any folder.
			this.ormSettings.cfclocation = this.rootDirectoryPath & "models/entities/";
			// Note: without this argument, you will have a 'Session is closed!' error everytime you hit a function that processes a database transaction simultaneously. Use a transaction tag to commit the data instead.
			this.ormsettings.flushAtRequestEnd = false;
			// Oracle on Adobe ColdFusion: ids come from a sequence (DatabaseOrmTypes.cfc), so Hibernate holds a new row until it flushes,
			// where an identity column made it insert at once. Rows saved outside a transaction are written at the end of the request.
			if (getIniValue("databaseType") eq "oracle" and not structKeyExists(server, "lucee")) {
				this.ormsettings.flushAtRequestEnd = true;
			}
			// Unfortunately, on occasion, there are database deadlocks. I want to set a quick timeout in order to convserve server resources.
			this.ormSettings.queryTimeout = 5;
			// Escape reserved database keywords (such as 'Role') which cause generic errors.
			this.ormsettings.hibernate.globally_quoted_identifiers = true;
			// Enable ORM offset in queries.
			this.ormsettings.legacy_limit_handler = true;
			// Always throw errors if present
			this.ormsettings.skipCFCWithError = false;
			// Inspects the database for mapping
			this.ormsettings.useDBForMapping = false;
			// Typically we want to enable secondary cache allowing us to use the cachedwithin argument on HQL queries, however, a new CF2023 ColdFusion bug makes this problematic as there are errors. See https://tracker.adobe.com/#/view/CF-4219346.
			this.ormSettings.secondaryCacheEnabled = false;
			// Log SQL (set to true in dev environments)
			this.ormsettings.logsql = false;
			// The Blog and BlogOption entities tell the application when they are saved (postUpdate/postInsert), so the settings
			// kept in memory between requests are read again on the next request (2026-12-09, see loadBlogRows).
			this.ormsettings.eventhandling = true;
			// Only use this when debugging: this.ormsettings.skipCFCWithError = true
			// Set a flag that ORM has been initialized
			this.ormInitialized = true;

		} // if (len(ormDsn))

	}

	/* 2026-12-21, SQLite on Lucee. Lucee's ORM extension is an OSGi bundle with Hibernate inside it, so Hibernate can't see a
	dialect in a jar of the server's own (tomcat/lib): the SQLite dialect is installed as a fragment of that bundle,
	lib/sqlite/sqlite-dialect-orm-fragment-0.2.0.jar (gwenn's sqlite-dialect 0.2.0, public domain, with a fragment manifest).
	Lucee keeps it installed across restarts; this only looks once per server start, and never stops the blog from starting. */
	private void function ensureSqliteDialectOnLucee() output="false" {
		var bundleContext = "";
		var bundle = "";
		var hosts = [];
		var fragmentFound = false;
		var jarPath = getDirectoryFromPath(getCurrentTemplatePath()) & "lib/sqlite/sqlite-dialect-orm-fragment-0.2.0.jar";
		var toRefresh = "";
		if (structKeyExists(server, "galaxieSqliteDialect")) {
			return;
		}
		try {
			bundleContext = createObject("java", "lucee.loader.engine.CFMLEngineFactory").getInstance().getBundleContext();
			for (bundle in bundleContext.getBundles()) {
				if ((bundle.getSymbolicName() ?: "") eq "org.sqlite.hibernate.dialect.fragment") {
					fragmentFound = true;
				} else if ((bundle.getSymbolicName() ?: "") eq "orm-extension") {
					arrayAppend(hosts, bundle);
				}
			}
			if (not fragmentFound and fileExists(jarPath)) {
				bundleContext.installBundle("file:" & replace(jarPath, "\", "/", "all"));
				// The ORM extension takes the fragment in when it is resolved again.
				toRefresh = createObject("java", "java.util.ArrayList");
				for (bundle in hosts) {
					toRefresh.add(bundle);
				}
				bundleContext.getBundle(0).adapt(createObject("java", "org.osgi.framework.wiring.FrameworkWiring").getClass()).refreshBundles(toRefresh, javaCast("null", ""));
				sleep(3000);
				writeLog(file = "application", type = "information", text = (request.galaxieLogSite ?: "") & "Galaxie Blog: the SQLite dialect was added to Lucee's ORM extension.");
			}
			server.galaxieSqliteDialect = true;
		} catch (any cfcatch) {
			writeLog(file = "application", type = "error", text = (request.galaxieLogSite ?: "") & "Galaxie Blog: the SQLite dialect could not be added to Lucee's ORM extension: #cfcatch.message#");
		}
	}

	// One host only: send www.example.com to example.com (or the reverse - whichever the blog's own URL uses) with
	// a permanent redirect. Both host names served the site, and the session cookies are host-only, so each one had its
	// own separate login: logged in on www., the editor's Preview link (built without www.) showed an unreleased page as
	// not found, because on that host you were logged out. Also stops search engines seeing two copies of every page.
	// Only when the two names differ by a leading "www." - never for any other host (localhost, an IP, a different
	// domain) - and only for GET/HEAD, so a form post or an AJAX save is never redirected and lost.
	// Called for admin pages too (2026-10-09): the admin returned out of OnRequestStart before this ran, so it stayed on
	// the other host while its windows' AJAX GETs to ProxyController.cfc were redirected - to a host where the admin was
	// not logged in - and every window failed. Requests for a .cfc are never redirected for the same reason; the page that
	// makes them has already been sent to the right host.
	private void function redirectToCanonicalHost() output="false" {
		var requestHostName = lCase(listFirst(cgi.http_host, ":"));
		var canonicalHostName = "";
		var requestUriForRedirect = "";
		var requestPathForRedirect = "";
		var requestQueryForRedirect = "";
		var blogHostUrlParts = "";
		var redirectProtocol = "";
		var redirectPort = "";
		if (not structKeyExists(application, "blogDomain") or not structKeyExists(application, "blogHostUrl")) {
			return;
		}
		canonicalHostName = lCase(application.blogDomain);
		// Not for plugin addresses (route.cfm, 2026-12-13): a fediverse handle is often on the bare domain while the blog is on www,
		// and the 301 had no length, which Mastodon reads as a broken connection. route.cfm answers on either host.
		if (len(canonicalHostName) and requestHostName neq canonicalHostName
				and (requestHostName eq "www." & canonicalHostName or "www." & requestHostName eq canonicalHostName)
				and listFindNoCase("GET,HEAD", cgi.request_method)
				and listLast(cgi.script_name, ".") neq "cfc"
				and listLast(cgi.script_name, "/") neq "route.cfm") {
			/* The address as the visitor typed it, before any URL rewrite: IIS's URL Rewrite keeps it in
			HTTP_X_ORIGINAL_URL, Apache in REQUEST_URI. Otherwise fall back to the script plus path info, which serves the
			same page (eg. /index.cfm/docs-page). */
			if (structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)) {
				requestUriForRedirect = cgi.http_x_original_url;
			} else if (structKeyExists(cgi, "request_uri") and len(cgi.request_uri)) {
				requestUriForRedirect = cgi.request_uri;
			} else {
				requestUriForRedirect = cgi.script_name & cgi.path_info & (len(cgi.query_string) ? "?" & cgi.query_string : "");
			}
			// Some servers' REQUEST_URI leaves out the query string (eg. ?showPendingPosts) - put it back.
			if (len(cgi.query_string) and not find("?", requestUriForRedirect)) {
				requestUriForRedirect = requestUriForRedirect & "?" & cgi.query_string;
			}
			// Never to /index.cfm (2026-12-10, SEO audit: www.galaxieblog.org/ went to galaxieblog.org/index.cfm, because a web server in
			// front hands the folder's own page over as REQUEST_URI). /index.cfm becomes /, and /index.cfm/a-post becomes /a-post when a
			// rewrite rule is in place. Inline, not blog.cfc cleanIndexPath: the blog component may not exist yet on this request.
			requestPathForRedirect = reReplaceNoCase(listFirst(requestUriForRedirect & " ", "?"), " $", "");
			requestQueryForRedirect = find("?", requestUriForRedirect) ? mid(requestUriForRedirect, find("?", requestUriForRedirect), len(requestUriForRedirect)) : "";
			requestPathForRedirect = reReplaceNoCase(requestPathForRedirect, "/index\.cfm$", "/");
			if (structKeyExists(application, "serverRewriteRuleInPlace") and isBoolean(application.serverRewriteRuleInPlace) and application.serverRewriteRuleInPlace) {
				requestPathForRedirect = reReplaceNoCase(requestPathForRedirect, "/index\.cfm/", "/");
			}
			requestUriForRedirect = (len(requestPathForRedirect) ? requestPathForRedirect : "/") & requestQueryForRedirect;
			blogHostUrlParts = parseUri(application.blogHostUrl);
			redirectProtocol = len(blogHostUrlParts.protocol) ? blogHostUrlParts.protocol : (cgi.https eq "on" ? "https" : "http");
			// Keep a port if the blog's own URL has one (eg. a dev server on :8500).
			redirectPort = len(blogHostUrlParts.port) ? ":" & blogHostUrlParts.port : "";
			location(url="#redirectProtocol#://#canonicalHostName##redirectPort##requestUriForRedirect#", statusCode=301, addToken=false);
		}
	}

	// ?theme= on the home page only (2026-11-12). The Themes menu linked to "?theme=<alias>" with no path in front, so on
	// every page it pointed at that same page with ?theme= added. A scraper on hundreds of home connections took each theme on
	// each page (thousands of addresses) every 8 hours, about 240 at a time, and galaxieblog.org's database dropped connections
	// ("Connection is closed", hundreds of errors). robots.txt already says Disallow: /*?theme=; that scraper ignores it.
	// The menu now links to the home page (baseUrl/?theme=). Any other page asked for with ?theme= is sent, with a 301, to the
	// same address without it, before any database work: a visitor who followed an old link still gets the theme (the theme
	// cookie is set here, as getSelectedThemeAlias would), and a bot gets the plain page it already knows.
	// Only GET and HEAD; never a .cfc.
	private void function moveThemeToHomeOnly() output="false" {
		var requestUri = "";
		var requestPath = "";
		var homePath = "";
		var keptPairs = [];
		var pair = "";
		if (not structKeyExists(url, "theme") or not listFindNoCase("GET,HEAD", cgi.request_method) or listLast(cgi.script_name, ".") eq "cfc") {
			return;
		}
		// The address as the visitor asked for it, before any URL rewrite (same order as redirectToCanonicalHost).
		if (structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)) {
			requestUri = cgi.http_x_original_url;
		} else if (structKeyExists(cgi, "request_uri") and len(cgi.request_uri)) {
			requestUri = cgi.request_uri;
		} else {
			requestUri = cgi.script_name & cgi.path_info;
		}
		requestPath = listFirst(requestUri, "?");
		// The home page: baseUrl, baseUrl/ or baseUrl/index.cfm (baseUrl is "" for a blog at the root, "/blog" in a folder).
		homePath = reReplaceNoCase(requestPath, "/(index\.cfm)?/?$", "");
		if (homePath eq (application.baseUrl ?: "")) {
			return;
		}
		// Keep the visitor's choice, as getSelectedThemeAlias does (it's only used when no theme is selected).
		if (reFind("^[A-Za-z0-9_-]{1,60}$", url.theme)) {
			cfcookie(name="theme", value="#url.theme#");
		}
		// Same address, every other parameter kept.
		for (pair in listToArray(cgi.query_string, "&")) {
			if (lCase(urlDecode(listFirst(pair, "="))) neq "theme") {
				arrayAppend(keptPairs, pair);
			}
		}
		location(url="#requestPath##arrayLen(keptPairs) ? '?' & arrayToList(keptPairs, '&') : ''#", statusCode=301, addToken=false);
	}

	// ?mode=month on the home page only (2026-11-17, galaxieblog Error Log 213, 347 hits). The Monthly Archives pod linked to
	// "?mode=month&month=..&year=.." with no path in front - the same missing slash as the Themes menu above - so on every page it
	// pointed at that page with the month added, and crawlers fetched every page for every month (each one database work). The pod
	// now links to the home page. A month archive asked for on any other page is sent, with a 301, to the home page's month archive,
	// before any database work. Only GET and HEAD; never a .cfc.
	private void function moveMonthArchiveToHome() output="false" {
		var requestUri = "";
		var requestPath = "";
		var homePath = "";
		if (not structKeyExists(url, "mode") or url.mode neq "month" or not listFindNoCase("GET,HEAD", cgi.request_method) or listLast(cgi.script_name, ".") eq "cfc") {
			return;
		}
		if (structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)) {
			requestUri = cgi.http_x_original_url;
		} else if (structKeyExists(cgi, "request_uri") and len(cgi.request_uri)) {
			requestUri = cgi.request_uri;
		} else {
			requestUri = cgi.script_name & cgi.path_info;
		}
		requestPath = listFirst(requestUri, "?");
		homePath = reReplaceNoCase(requestPath, "/(index\.cfm)?/?$", "");
		if (homePath eq (application.baseUrl ?: "")) {
			return;
		}
		if (isValid("integer", url.month ?: "") and isValid("integer", url.year ?: "") and url.month gte 1 and url.month lte 12 and url.year gte 1990 and url.year lte 2200) {
			location(url="#(application.baseUrl ?: '')#/?mode=month&month=#int(url.month)#&year=#int(url.year)#", statusCode=301, addToken=false);
		}
		// A month that isn't one: the page on its own.
		location(url="#requestPath#", statusCode=301, addToken=false);
	}

	// File probes (2026-11-17, galaxieblog Error Log 201/202/216). Scanners ask for files through index.cfm - /index.cfm/.msmtprc,
	// /index.cfm/wp-config.php.txt, /index.cfm/secrets/anthropic.json - and each one used to go through the whole page, database and
	// all, and under a burst the database dropped connections. No Galaxie address has a dot after index.cfm (aliases are letters,
	// digits and dashes), so such a request gets the plain not-found page at once, before any database work.
	// Junk in the query string (2026-11-19, owner). Scanners send things like ?postId=86' or ?mode=month+AND+1=2. Each one
	// used to be a full page build (every different address misses the page cache), and on galaxieblog.org a burst of them on 11-18
	// (sitios-scanner, 32 requests) left the database unable to answer and timed pages out. Galaxie only ever uses these parameters with
	// simple values, so anything else gets a plain 400 here, before any database work. The admin is left alone. Empty values pass.
	private void function rejectBadInput() output="true" {
		var name = "";
		var value = "";
		var bad = "";
		// Numbers (catid, category and tag: a list of them).
		var numberParams = "postId,month,year,day,page,categoryId,tagId";
		var numberListParams = "catid";
		// Plain words.
		var wordParams = "mode,mode2";
		// Names and aliases: anything but quotes, brackets, <, >, =, ;, spaces and backslashes. postedby is left out: an author
		// may be O'Brien.
		var nameParams = "theme,entry,alias,category,tag";
		var booleanParams = "thumbnail,kcard";
		if (isAdminRequest()) { return; }
		// A component's method (2026-11-19, scanners on GA's demo/WorldCountries.cfc sent getStates'[0] and SQL): a method name
		// is a plain name, so anything else is turned away here instead of ending up in the error log as "method not found".
		// Read from the request itself: Adobe ColdFusion takes "method" out of the url and form scopes for a .cfc request.
		try {
			value = getPageContext().getRequest().getParameterValues("method");
			if (not isNull(value)) {
				for (name in value) {
					if (len(trim(name)) and not reFind("^[A-Za-z_][A-Za-z0-9_]{0,99}$", trim(name))) {
						bad = "method";
					}
				}
			}
		} catch (any cfcatch) {}
		if (not len(bad) and ((structKeyExists(url, "method") and (not isSimpleValue(url.method) or (len(url.method) and not reFind("^[A-Za-z_][A-Za-z0-9_]{0,99}$", url.method))))
			or (structKeyExists(form, "method") and (not isSimpleValue(form.method) or (len(form.method) and not reFind("^[A-Za-z_][A-Za-z0-9_]{0,99}$", form.method)))))) {
			bad = "method";
		}
		name = "";
		value = "";
		for (name in url) {
			if (len(bad)) { break; }
			value = isSimpleValue(url[name]) ? trim(url[name]) : "x'";
			if (not len(value)) { continue; }
			if (listFindNoCase(numberParams, name) and not reFind("^[0-9]{1,10}$", value)) {
				bad = name;
			} else if (listFindNoCase(numberListParams, name) and not reFind("^[0-9]{1,10}(,[0-9]{1,10})*$", value)) {
				bad = name;
			} else if (listFindNoCase(wordParams, name) and not reFind("^[A-Za-z]{1,20}$", value)) {
				bad = name;
			// Plain checks for the backslash and white space: Adobe ColdFusion's regex rejects \s and \\ inside brackets.
			} else if (listFindNoCase(nameParams, name) and (reFind("['""<>()=;]", value) or find(chr(92), value) or reFind("[ #chr(9)##chr(10)##chr(13)#]", value))) {
				bad = name;
			} else if (listFindNoCase(booleanParams, name) and not listFindNoCase("true,false,yes,no,1,0", value)) {
				bad = name;
			}
			if (len(bad)) { break; }
		}
		if (not len(bad)) { return; }
		// statuscode only: Adobe ColdFusion 2025 doesn't take statustext here.
		cfheader(statuscode="400");
		cfcontent(type="text/plain; charset=utf-8", reset="true");
		writeOutput("Bad request.");
		abort;
	}

	private void function stopPluginCode() output="true" hint="A plugin's .cfm and .cfc files run only inside the blog (Plugins.cfc, the Plugins window), never when asked for by address, so nothing a plugin writer leaves as a page or a remote function can be reached from outside (2026-11-23)." {
		var root = replace(this.rootDirectoryPath, "\", "/", "all");
		var requested = replace(getBaseTemplatePath(), "\", "/", "all");
		root = (right(root, 1) eq "/" ? root : root & "/") & "plugins/";
		if (compareNoCase(left(requested, len(root)), root) neq 0) {
			return;
		}
		cfheader(statuscode="404");
		cfcontent(type="text/plain; charset=utf-8", reset="true");
		writeOutput("Not found.");
		abort;
	}

	// Custom feeds (2026-12-14, models/services/CustomFeeds.cfc). The site's rewrite rule hands /feed/photography to
	// index.cfm/feed/photography; without one, /index.cfm/feed/photography is the same. When a custom feed has that address, rss.cfm
	// makes it here (?feed= is how rss.cfm is told which); any other /feed/... address goes on to index.cfm as before.
	private void function customFeedRequest() output="true" {
		var afterPage = "";
		var found = [];
		if (listLast(cgi.script_name, "/") neq "index.cfm" or not structKeyExists(application, "blog") or not structKeyExists(application.blog, "customFeeds")) {
			return;
		}
		afterPage = reReplaceNoCase(trim(cgi.path_info), "^.*?index\.cfm", "");
		found = reMatchNoCase("^/+feed/+[a-z0-9-]{1,60}/*$", afterPage);
		if (not arrayLen(found)) {
			return;
		}
		afterPage = lCase(reReplace(reReplaceNoCase(afterPage, "^/+feed/+", ""), "/+$", ""));
		if (structIsEmpty(application.blog.customFeeds.findFeed(afterPage))) {
			return;
		}
		url.feed = afterPage;
		include "rss.cfm";
		abort;
	}

	// Languages (5.35, models/Translations.cfc). On a blog that offers more than one language, an address that starts with one of its
	// languages (/fr/2026/12/19/mon-article, or /index.cfm/fr/... without a rewrite rule) is a page in that language: request.galaxieLanguage
	// is its code, and parseses.cfm and index.cfm read the rest of the address (request.galaxieLanguagePath). The windows and feeds the
	// page calls get ?lang=fr. /fr/rss.cfm and /fr/atom.cfm are the language's feeds. A blog with one language does nothing here.
	private void function languageRequest() output="true" {
		var translations = "";
		var afterPage = "";
		var code = "";
		var rest = "";
		var language = {};
		var previewHidden = false;
		if (isAdminRequest() or not structKeyExists(application, "blog")) {
			return;
		}
		try {
			translations = application.blog.getTranslations();
			// An editor's preview (See it as visitors do, ?showPendingPosts) opens a language that isn't shown to readers yet.
			previewHidden = structKeyExists(url, "showPendingPosts") and translations.hasHidden() and application.Udf.isLoggedIn();
			if (not translations.isOn() and not previewHidden) {
				return;
			}
		} catch (any cfcatch) {
			return;
		}
		if (listLast(cgi.script_name, "/") eq "index.cfm") {
			afterPage = reReplaceNoCase(reReplaceNoCase(trim(cgi.path_info), "^.*?index\.cfm", ""), "^/*", "/");
			code = translations.fromPath(afterPage, previewHidden);
			if (len(code)) {
				rest = translations.stripPrefix(afterPage, code);
				request.galaxieLanguagePath = rest;
			}
		}
		// A component is called with the language in a header (blogJsContent.cfm): Adobe ColdFusion takes ?lang= for an argument of the function.
		if (not len(code) and (len(url.lang ?: "") or len(cgi.http_x_galaxie_language)) and len(url.lang ?: "") le 20 and len(cgi.http_x_galaxie_language) le 20) {
			language = translations.findLanguage(len(url.lang ?: "") ? url.lang : cgi.http_x_galaxie_language, not previewHidden);
			if (not structIsEmpty(language) and not language.isMain) {
				code = language.code;
			}
		}
		if (not len(code)) {
			return;
		}
		request.galaxieLanguage = code;
		request.galaxieLanguagePrefix = translations.prefixFor(code);
		// Cached pieces of a page (includes/helpers/galaxieCache.cfm) are kept apart for each language.
		request.galaxieCacheSuffix = "+lang=" & lCase(code);
		if (reFindNoCase("^/(rss|atom)\.cfm$", rest)) {
			url.lang = code;
			include "#lCase(listFirst(listLast(rest, "/"), "."))#.cfm";
			abort;
		}
	}

	// ?showText=comments.reply (5.35), from the Wording editor (Languages window): the page marks that one phrase, and
	// assets/js/galaxieShowText.js scrolls to it and highlights it. Only for someone signed in who may open that window, and only for
	// this request: request.galaxieShowText is what models/Galaxie.cfc t() looks for, and nothing made with it is cached
	// (includes/helpers/galaxieCache.cfm). For anyone else the address does nothing.
	private void function showTextRequest() output="false" {
		var key = isSimpleValue(url.showText) ? trim(url.showText) : "";
		try {
			if (cgi.request_method neq "GET" or listLast(cgi.script_name, ".") neq "cfm" or not reFind("^[A-Za-z0-9_.-]{1,100}$", key)
				or not application.Udf.isLoggedIn() or not application.blog.users.windowOpens("160") or not application.blog.getLanguage().has(key, "en")) {
				return;
			}
		} catch (any cfcatch) {
			return;
		}
		request.galaxieShowText = key;
		cfheader(name="Cache-Control", value="private, no-store");
	}

	private void function stopFileProbes() output="true" {
		// Only what comes after the page: behind a rewrite rule (IIS), path_info can carry the page itself, eg.
		// /blog/index.cfm/2026/11/16/my-post, so the ".cfm/" part is taken off first, as index.cfm does.
		var afterPage = reReplaceNoCase(reReplaceNoCase(trim(cgi.path_info), ".+\.cfm/? *", ""), "^/+", "");
		// An author's page is built from their name (postedby/J._R._Smith), which may have a dot: never stopped here.
		// A language's feeds (/fr/rss.cfm, /fr/atom.cfm, 5.35) are answered by languageRequest.
		if (listLast(cgi.script_name, "/") neq "index.cfm" or not find(".", afterPage) or reFindNoCase("^postedby/", afterPage) or reFindNoCase("^[a-z]{2,3}(-[a-z0-9]{2,8}){0,2}/(rss|atom)\.cfm$", afterPage)) {
			return;
		}
		onMissingTemplate(cgi.script_name & cgi.path_info);
		abort;
	}

	// Old addresses (2026-11-17, owner: importing from WordPress and other blogs). An imported post keeps its address from the old
	// blog in the PostOldUrl table (models/BlogPackage.cfc saveOldUrls); a visit to that address gets a 301 to the post's address
	// here, so old links and search results keep working. The addresses are read once into application.galaxieOldUrls (an import
	// clears it); a blog that never imported any has an empty list and nothing more is done. Only GET and HEAD, never the admin.
	private void function intranetGate() output="false"
			hint="Intranet mode (2026-11-19, owner, members-only step 5; Sign-in Options, Windows): a visitor who isn't signed in as a member or an admin user is sent to Windows sign-in, which IIS answers without asking on a PC in the domain, and comes back to the page they asked for. The admin site, the sign-in pages, the scheduled services and the components stay reachable: they do their own checks." {
		var path = "";
		var base = application.baseUrl ?: "";
		var open = "";
		var back = "";
		var again = {};
		try {
			if (not structKeyExists(application, "signIn") or application.signIn.getSetting("windowsIntranet", "0") neq "1") {
				return;
			}
			if (not createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.WindowsSignIn" : "models.WindowsSignIn").init(application.signIn).isIntranet()) {
				return;
			}
			path = cgi.script_name;
			if (len(base) and left(path, len(base)) eq base) { path = mid(path, len(base) + 1, len(path)); }
			for (open in listToArray("/admin/,/signin/,/api/,/tools/,/common/services/,/installer/")) {
				if (left(path, len(open)) eq open) { return; }
			}
			if (structKeyExists(session, "loggedIn") and isBoolean(session.loggedIn) and session.loggedIn) { return; }
			// Back to the very page: a post's address goes on after index.cfm (path_info), which IIS sometimes repeats in full.
			back = cgi.script_name & ((len(cgi.path_info) and cgi.path_info neq cgi.script_name) ? cgi.path_info : "") & (len(cgi.query_string) ? "?" & cgi.query_string : "");
			if (structKeyExists(application, "members") and not structIsEmpty(application.members.getCurrentMember())) {
				// Signed in, but Windows last confirmed their groups too long ago (2026-12-17, Members.cfc signInAgain): check again, which a PC in the domain does without asking.
				again = cgi.request_method eq "GET" ? application.members.signInAgain(returnUrl = back) : { "needed": false, "url": "" };
				if (not again.needed or not find("/signin/windows/", again.url)) { return; }
				again = application.members.signInAgain(returnUrl = back, auto = true);
				if (not again.needed) { return; }
			}
		} catch (any cfcatch) {
			// Anything unexpected while checking: let the page decide (members-only posts still check for themselves).
			return;
		}
		location(url="#base#/signin/windows/member.cfm?returnUrl=#encodeForUrl(back)#", addToken=false);
	}

	private void function moveOldAddress() output="false" {
		var q = "";
		var row = "";
		var requestUri = "";
		var key = "";
		var target = "";
		if (not listFindNoCase("GET,HEAD", cgi.request_method) or listLast(cgi.script_name, ".") eq "cfc" or not structKeyExists(application, "blog")) {
			return;
		}
		if (not structKeyExists(application, "galaxieOldUrls")) {
			application.galaxieOldUrls = {};
			try {
				q = queryExecute("SELECT OldPath, PostRef FROM PostOldUrl WHERE BlogRef = :blogId", { blogId: { value: application.BlogDbObj.getBlogId(), cfsqltype: "cf_sql_integer" } });
				for (row in q) { application.galaxieOldUrls[row.OldPath] = row.PostRef; }
			} catch (any cfcatch) {
				// No table yet: no imported addresses.
			}
		}
		if (structIsEmpty(application.galaxieOldUrls)) { return; }
		// The address as the visitor asked for it, before any URL rewrite (as moveThemeToHomeOnly reads it).
		if (structKeyExists(cgi, "http_x_original_url") and len(cgi.http_x_original_url)) {
			requestUri = cgi.http_x_original_url;
		} else if (structKeyExists(cgi, "request_uri") and len(cgi.request_uri)) {
			requestUri = cgi.request_uri;
		} else {
			requestUri = cgi.script_name & cgi.path_info;
		}
		// Some servers leave the query string out of REQUEST_URI; WordPress's ?p= links need it.
		if (not find("?", requestUri) and len(cgi.query_string)) {
			requestUri = requestUri & "?" & cgi.query_string;
		}
		if (findNoCase("/admin/", requestUri)) { return; }
		// Made again when it's one from before publicOldPath (2026-12-10): the application scope outlives an update.
		if (not structKeyExists(application, "galaxiePackageHelper") or not structKeyExists(application.galaxiePackageHelper, "publicOldPath")) {
			application.galaxiePackageHelper = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.BlogPackage" : "models.BlogPackage").init();
		}
		key = application.galaxiePackageHelper.normalizeOldPath(requestUri);
		// A post's own old address (a changed alias, 2026-12-10) is kept without /index.cfm, so the address works either way.
		if (len(key) and not structKeyExists(application.galaxieOldUrls, key)) {
			key = application.galaxiePackageHelper.publicOldPath(requestUri);
		}
		if (not len(key) or not structKeyExists(application.galaxieOldUrls, key)) { return; }
		try {
			target = application.blog.posts.getPostUrlByPostId(application.galaxieOldUrls[key]);
		} catch (any cfcatch) { return; }
		// Never back to the same address.
		if (len(target) and application.galaxiePackageHelper.normalizeOldPath(target) neq key and application.galaxiePackageHelper.publicOldPath(target) neq application.galaxiePackageHelper.publicOldPath(requestUri)) {
			location(url="#target#", statusCode=301, addToken=false);
		}
	}

	private void function setLogSite() output="false" hint="Sets request.galaxieLogSite, the [site] that starts every log line Galaxie writes, from the blog's address in its settings (application.blogHostUrl), such as [savewoodcreek.org/blog]. Before the settings are read it stays the host name." {
		var site = "";
		try {
			if (len(application.blogHostUrl ?: "")) {
				site = reReplaceNoCase(application.blogHostUrl, "^https?://(www\.)?", "");
				site = reReplace(site, "/+$", "");
			}
		} catch (any cfcatch) {}
		if (len(site)) {
			request.galaxieLogSite = "[" & site & "] ";
		}
	}

	function OnRequestStart() {

		/* Suppresses the raw whitespace this function's own cfset/cfif plumbing would otherwise emit on
		every single request (confirmed directly: hitting a plain remote-CFC method produced 1600+ blank lines
		before the real JSON/content). Off by default only for a session that's explicitly turned it back on via
		TestUtility.cfc's setSuppressOutput(false) - see that function's own comment for when you'd actually want
		that (debugging one of the "debug"-gated cfoutput blocks further down in this same function). Reset to
		"false" again below (line ~730ish) before the real page template renders, and again just below for admin
		requests specifically - enablecfoutputonly is a request-wide setting, so it has to be turned back off
		before handing off to anything that relies on plain (non-cfoutput) HTML output, or that output would be
		silently swallowed too. */
		var outputSuppressionEnabled = true;
		if (structKeyExists(session, "outputSuppressionEnabled")) {
			outputSuppressionEnabled = session.outputSuppressionEnabled;
		}
		setting enablecfoutputonly="#outputSuppressionEnabled#";

		// The site at the start of every log line (see request.galaxieLogSite at the top).
		setLogSite();

		// Junk in the query string gets a 400 before anything else runs (2026-11-19) - see rejectBadInput() above.
		rejectBadInput();
		// The code in plugins/ is never a page (2026-11-23): only a plugin's assets/ folder may be read from the web.
		stopPluginCode();

		// How plain SQL says yes and no on this database (an admin page doesn't always run prepareBlog, which sets them).
		if (not structKeyExists(application, "sqlTrue") or not structKeyExists(application, "sqlDayStart") or not structKeyExists(application, "sqlNotBlank") or (len(application.databaseType ?: "") and (application.sqlBooleansFor ?: "") neq application.databaseType)) {
			setSqlBooleans();
		}

		// Requests for templates in the /admin/ folder are handled by the admin logic (logon, session flags, etc.) instead of the site logic below.
		if (isAdminRequest()) {
			/* The first page opened after a restart can be an admin page (2026-12-16). Nothing had been set up yet then, so the admin
			answered "This site is not available right now" (503) until someone opened the home page. */
			if (not structKeyExists(application, "init") or not structKeyExists(application, "Udf")) {
				// A blog that isn't installed yet: the home page leads to the installer. Its folder comes from this address, as getBaseUrl() doesn't know it before the installation.
				if (variables.reinstallIni or variables.reinstallDb or not isBoolean(getInstalled()) or not getInstalled()) {
					location(url="#reReplaceNoCase(cgi.script_name, '^(.*)/admin/.*$', '\1')#/index.cfm", addToken=false);
				}
				prepareBlog();
			}
			/* adminRequestStart() (and everything the admin interface renders afterward) relies on plain HTML
			output throughout, not exclusively cfoutput-wrapped content - reset before handing off, so none of
			that gets silently suppressed by the setting above. */
			setting enablecfoutputonly="false";
			// Keep the admin on the same host as its windows AJAX calls (see redirectToCanonicalHost).
			redirectToCanonicalHost();
			adminRequestStart();
			return true;
		}

		// The settings, the Blog and BlogOption rows and the application's components.
		prepareBlog();

		// If the database is too old for the site to run (see the function), visitors get a 'being updated' page until the database is updated. This is done last, after every application setting has been read, as the administrative site (which the administrator is sent to) and the error handler need those settings.
		databaseUpdateGate();

		// A post's address on the blog it was imported from (WordPress and others) sends visitors to its new address.
		moveOldAddress();

		// Intranet mode (2026-11-19, members-only step 5): the whole site only for signed-in people.
		intranetGate();

		// Closing half of the pair at the top of this function - restore normal output before the real
		// (non-admin) page template takes over, which relies on plain HTML output throughout.
		setting enablecfoutputonly="false";

		// The page's language (5.35): /fr/... on a blog that offers French, or ?lang=fr on the windows and feeds. Before the custom feeds,
		// so /fr/rss.cfm is the French feed.
		languageRequest();

		// The Wording editor's See it links (5.35, ?showText=key), for an administrator only.
		if (structKeyExists(url, "showText")) {
			showTextRequest();
		}

		// A custom feed's address (2026-12-14), eg. /feed/photography: answered here, before index.cfm starts the page.
		customFeedRequest();

	}

	private void function prepareBlog() output="true" hint="Everything the blog needs before a page can run. Every page of the site runs it; an admin page runs it only when it is the first page after a start (2026-12-16)." {
		var init = "";

		// Error emails and the error/lock storm trackers.
		setUpErrorThrottle();
		// ?init, ?reinit, ?reloadOrm and ?appStop, and the ORM check.
		handleReloadRequests();
		// The version, paths, ini file, datasource, the one-host and bot redirects, ORM and the first-time installer.
		loadEnvironment();
		// The component paths, the server's file types, the Blog and BlogOption objects and the application's components.
		createServices();
		// The settings from Blog Options and the blog's settings.
		loadBlogSettings();
		// Phones and tablets.
		detectDevice();

		// Initialize the application if it has not already been done.
		if (not isDefined("application.init")) {
			init = this.applicationInit();
		}

	}

	private void function setUpErrorThrottle() {

		// Errors are emailed to the blog owner (the email address in the blog settings) when Send Diagnostics is checked in the blog options. A copy also goes to the developer of Galaxie Blog, to help to find bugs, but only when the owner ticks Send a copy to Galaxie Blog's developer in Blog Options (2026-11-04; off unless ticked, and never for bot probes - blog.cfc developerCopyOn). Only the error, its address and the stack trace are sent, no form values. To send the copy to somebody else, or to not send it, put developerEmail=name@example.com (or developerEmail= with nothing after it) in galaxie.ini.cfm. The file is only read when the application starts or is reinitialized.
		if (not structKeyExists(application, "developerEmailAddress") or isDefined("URL.init") or isDefined("URL.reinit")) {
			application.developerEmailAddress = "gregoryalexander77@gmail.com";
			try {
				// getProfileString returns an empty string for a key that is not there and for a key without a value, so look for the key.
				if (listFindNoCase(getProfileSections(iniFilePath())["default"], "developerEmail")) {
					application.developerEmailAddress = getIniValue("developerEmail");
				}
			} catch (any cfcatch) {}
		}

		/* ****************************************************************************************
				Error/lock storm throttling - tunable settings and in-memory trackers.
				Used by onError (below) and blog.cfc's isTemporarilyTimedOut/recordDatabaseLockError/
				shouldSendErrorEmail/getAndClearSuppressedErrorEmailCount to stop a bot that is hammering
				the site (and causing org.hibernate.exception.LockAcquisitionException DB lock errors)
				from also flooding the ErrorLog table and the developer/blog owner's inbox.
				Note: this whole block must be guarded by structKeyExists - OnRequestStart runs on
				*every* request (there is no onApplicationStart in this component), so without the guard
				these trackers - and every IP's timeout/lock counts - would be wiped out on every single
				page view instead of persisting for the life of the application.
		***************************************************************************************** */
		if (not structKeyExists(application, "dbLockTracker")) {
			lock name="galaxieBlog.initThrottleTrackers" type="exclusive" timeout="10" {
				if (not structKeyExists(application, "dbLockTracker")) {
					// How many org.hibernate.exception.LockAcquisitionException errors from the same IP, within dbLockTimeoutWindowSeconds, before that IP is placed into a temporary timeout.
					application.dbLockTimeoutThreshold = 5;
					application.dbLockTimeoutWindowSeconds = 60;
					// How long the temporary timeout lasts once triggered.
					application.dbLockTimeoutDurationMinutes = 15;
					// Per-IP sliding-window counters feeding the threshold above: ipAddress -> { windowStart, count }.
					application.dbLockTracker = structNew();
					// ipAddress -> the date/time its temporary timeout expires. Checked by isTemporarilyTimedOut(); never written to the database.
					application.temporaryTimeouts = structNew();

					// Global (not per-IP) error email rate limit, so a burst of many *different* errors across many different URLs/IPs can't flood the inbox either - the per-URL+message dedup in saveErrorLog only catches repeats of the exact same error.
					application.errorEmailMaxPerWindow = 5;
					application.errorEmailWindowSeconds = 300;
					application.errorEmailThrottle = { windowStart: now(), count: 0, suppressedCount: 0 };
				}
			}
		}

	}

	private boolean function reinitKeyMatches(required string key)
			hint="galaxie-release reinitializes the blog itself after an update (2026-12-22, multi-site management): it writes config/reinitKey.ini.cfm with a one-time key and opens ?reinit=1&reinitKey=<key>. Only a key of 32 or more characters, written in the last 10 minutes, works, and only once. Writing that file needs the server's own files, so the key gives nothing the updater doesn't already have; config/Application.cfc answers 404 to any request for the file." {
		var path = getRootDirectoryPath() & "config/reinitKey.ini.cfm";
		var saved = "";
		try {
			if (len(arguments.key) lt 32 or not fileExists(path)) {
				return false;
			}
			if (dateDiff("n", getFileInfo(path).lastModified, now()) gt 10) {
				fileDelete(path);
				return false;
			}
			saved = trim(getProfileString(path, "default", "key"));
			if (len(saved) lt 32 or hash(saved, "SHA-256") neq hash(arguments.key, "SHA-256")) {
				return false;
			}
			try {
				fileDelete(path);
			} catch (any deleteError) {
				// ColdFusion won't delete a read-only file, such as one the updater wrote as another user (2026-12-22): the key still
				// works only once, remembered in the server scope until the file is gone or older than 10 minutes.
				if (not structKeyExists(server, "galaxieUsedReinitKeys") or not isStruct(server.galaxieUsedReinitKeys)) {
					server.galaxieUsedReinitKeys = {};
				}
				if (structKeyExists(server.galaxieUsedReinitKeys, hash(saved, "SHA-256"))) {
					return false;
				}
				server.galaxieUsedReinitKeys[hash(saved, "SHA-256")] = now();
			}
			return true;
		} catch (any e) {
			return false;
		}
	}

	private void function handleReloadRequests() {
		var canReloadByUrl = false;
		var error = "";
		var Data = "";

		// Reload the ORM schema. Note: forcing this to load on every page load will create ORM related errors when including the mapPreview.cfm template. The error is 'Orm not configured...' most likely due to the ORMReload statement interfering with the ORM initialization. '
		// Security: URL.init/URL.reinit resets app-level vars and flushes all caches. Since this has real side effects, only allow it to be triggered via the URL when an administrator is already logged in (application.Udf.isLoggedIn() checks session.loggedin, the same session flag set by ProxyController.cfc's ajaxLogin() on successful admin login) - OR when we're in the middle of installing the blog (not getInstalled()), since the 7 part initial installer (installer/initial/step7Post.cfm) redirects here with ?init=1&install=true before any admin account exists to log into - OR when reinstallIni/reinstallDb are true (the developer-only flags declared at the top of this component, manually flipped by someone who already has file system access, used to force a re-run of the installer/data population). An anonymous request carrying ?init=1/?reinit=1 outside of these cases is silently ignored - no error, no indication the param was seen.
		/* 2026-11-20: reloading by address is for administrators who may change server settings (EditServerSetting), the
		same people the Refresh Site and Reload ORM icons are shown to. Any other admin user, or a page that tricks their
		browser into loading the address, can't reload the site. */
		canReloadByUrl = (structKeyExists(application, "Udf") and application.Udf.isLoggedIn()) and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting");
		// 2026-12-22 (multi-site management): or with the updater's one-time key (reinitKeyMatches).
		if (not canReloadByUrl and isDefined("URL.reinit") and isDefined("URL.reinitKey")) {
			canReloadByUrl = reinitKeyMatches(URL.reinitKey);
		}
		if ((isDefined("URL.init") or isDefined("URL.reinit")) and (canReloadByUrl or variables.reinstallIni or variables.reinstallDb or not getInstalled())) {
			// The ORM column types are set again on the next request (2026-12-09: their flag is in the server scope now, so it
			// outlives the application; before, a reinit set them again too).
			if (structKeyExists(server, "galaxieOrmTypesAppliedFor") and isStruct(server.galaxieOrmTypesAppliedFor)) {
				structDelete(server.galaxieOrmTypesAppliedFor, this.rootDirectoryPath);
			}

			// Reset the main app vars
			getRootDirectoryPath(true);
			application.siteUrl = getSiteUrl(true);
			// The blogHostUrl is the site URL minus the index.cfm.
			application.blogHostUrl = replaceNoCase(getSiteUrl(true), '/index.cfm', '');
			application.blogDomain = parseUri(application.blogHostUrl).host;
			application.baseUrl = getBaseUrl(true);
			application.dsn = getDsn(true);
			application.databaseType = getDatabaseType(true);
			setSqlBooleans();
			application.installed = getInstalled(true);
			// Ini file. Lucee change from application.blogIniPath to getIniPath()
			application.iniFile = expandPath(getBlogIniPath());
			// The off switches (blog.cfc isOff) are read again from galaxie.ini.cfm.
			structDelete(application, "galaxieSwitchesOff");
			// Make Galaxie.cfc and the other components again on this request (2026-11-23: they are made once per start).
			structDelete(application, "galaxieServicesBuilt");
			// The plugins are made again too (2026-12-14): a plugin is made once per start of the blog, so before, an uploaded
			// Plugin.cfc was used only after the plugin was turned off and on, or the server restarted. Same as Hooks.cfc clear():
			// every listener goes, and the next request adds back the webhooks, the API's change log and the plugins that are on.
			lock name="galaxieHooks_#application.applicationName#" type="exclusive" timeout="5" {
				application.galaxieHookListeners = {};
				structDelete(application, "galaxieWebhooksListening");
				structDelete(application, "galaxieApiChangesListening");
				structDelete(application, "galaxiePluginsLoaded");
			}
			// Read the Blog and BlogOption rows again, and check the ORM again (2026-12-09: both are kept between requests).
			structDelete(application, "blogRowsLoaded");
			structDelete(application, "ormHealthChecked");
			// Set the common component paths
			application.baseProxyUrl = getBaseProxyUrl(true);
			application.baseComponentPath = getBaseComponentPath(true);
			// Determine if the server supports webp images and woff fonts
			application.serverSupportsWebP = serverSupportsWebP(true);
			application.serverSupportsWoff2 = serverSupportsWoff2(true);
			// Point robots.txt at this blog's own sitemap (5.03).
			updateRobotsTxt();
			// Check the content indexes again on this start (DatabaseUpdater.cfc ensureContentIndexes; done once per blog).
			structDelete(application, "contentIndexesChecked");
			// And page collection addresses that a page also has (PageCollections.cfc fixPageCollectionAliasClashes).
			structDelete(application, "pageCollectionAliasesChecked");
			// And the database steps a new build brings (DatabaseUpdater.cfc runSteps).
			structDelete(application, "databaseStepsChecked");
			// And the SQL Server text columns (DatabaseUpdater.cfc ensureSqlServerUnicode).
			structDelete(application, "sqlServerUnicodeChecked");
			// The error summary and the developer copy setting are kept in memory: made again after a reinit, so uploaded changes to
			// ErrorDigest.cfc are used at once (2026-11-04), not only after the server restarts.
			structDelete(application, "errorDigest");
			structDelete(application, "galaxieDeveloperCopy");
			// Plugins load again from their files (2026-12-13), so an uploaded plugin is used at once, and its timers and the
			// minute task are asked for again.
			structDelete(application, "galaxiePluginsLoaded");
			structDelete(application, "galaxiePluginTaskChecked");

			// Flush our cache. It will not exist when first installing the blog
			try {
				// Note: each Kendo Theme has a cache. There are too many caches to try to flush so we are going to flush them all.
				// Clear everything from the scopecache library
				cfmodule(template="#getBaseUrl()#/includes/helpers/scopecache.cfm", scope="application", clearall="true");
				// Clear CF Caching
				cfcache(action="flush");
			} catch (any cfcatch) {
				error = 'cache does not exist';
			}
			// Delete the cached html files. The pages, comments, bio, cards, pods, header, footer, fonts and rss feeds are cached to disk by galaxieCache, and unlike the caches above they are not cleared by the cache flush, so after uploading new templates the old html would be served until it was cleared by hand. Each file is rebuilt the next time it is needed. This is the same function that clears the cache of a post when it is saved (type 'post'). The blog object may not exist yet when first installing the blog.
			try {
				application.blog.flushGalaxieCache(type='all');
			} catch (any cfcatch) {
			}
			/*
			Debugging note: if you change the blog folder after installation, you may need to print these vars to reset them.
			writeOutput("getSiteUrl(): #getSiteUrl()# application.BlogDbObj.getBlogUrl(): #application.BlogDbObj.getBlogUrl()# getProfileString(application.blogIniPath, "default", "blogUrl"): #getProfileString(application.blogIniPath, "default", "blogUrl")#<br/>");
			*/

		} // if (isDefined("URL.init") or isDefined("URL.reinit"))

		// TODO Check to see if ORM needs to be reloaded. Since CF2023 I have often had errors that one of the columns is missing in one of the entities. This function will check to see if the column exists. If the logic in this function throws an error, it will return a false and we will reload the page.
		// 2026-12-09: once per start of the blog (and after ?init, ?reinit or ?reloadOrm), not on every request: it cost a query
		// on every page view. A missing column shows up right after new files are uploaded, which is when the blog starts again.
		if (len(variables.dsn) and not structKeyExists(application, "ormHealthChecked")) {
			application.ormHealthChecked = true;
			/* 2026-12-20, PostgreSQL: the ids and keyword names in the entities are changed for it (DatabaseOrmTypes.cfc). If new
			files were copied over them since this server last checked (an update, a restore), ORM has just read the entities as
			shipped, and would number the rows from one counter that all tables share: check them on each start and read them again. */
			try {
				if (arrayLen(applyDatabaseOrmTypes(true))) {
					ORMReload();
				}
			} catch (any cfcatch) {
				writeLog(file = "application", type = "error", text = (request.galaxieLogSite ?: "") & "Galaxie Blog: the entities could not be checked for the database: #cfcatch.message#");
			}
			try {
				Data = ormExecuteQuery("
					SELECT new Map (
						Theme.ThemeSettingRef.DisplayBlogName as DisplayBlogName
					)
					FROM
						Theme as Theme
				");
				// The newest columns too (5.35, languages). A reinit after an update (galaxie-release) keeps the ORM the application
				// started with, which doesn't know a column the update brought: every feed and every link made from a post's id failed.
				ormExecuteQuery("SELECT new Map (Post.Language as Language, Post.TranslationGroup as TranslationGroup) FROM Post as Post WHERE Post.PostId = 0");
				ormExecuteQuery("SELECT new Map (PageCollection.Language as Language) FROM PageCollection as PageCollection WHERE PageCollection.PageCollectionId = 0");
			} catch (any cfcatch) {
				ORMReload();
			}
		}

		// Reload ORM
		// Security: ORMReload() is expensive and briefly disrupts every in-flight request against the ORM. Only allow ?reloadOrm=1 to trigger it when an administrator is already logged in (same application.Udf.isLoggedIn() check as above), OR when we're mid-install / a developer-forced reinstall is in progress (same reinstallIni/reinstallDb/not getInstalled() bypass used for URL.init/URL.reinit above) - the installer needs to be able to force an ORM reload before any admin account exists. An anonymous request carrying the param outside of these cases is silently ignored.
		if (isDefined("URL.reloadOrm") and (canReloadByUrl or variables.reinstallIni or variables.reinstallDb or not getInstalled())) {
			// 2026-10-13: set the long text columns for this database first (see applyDatabaseOrmTypes) - it otherwise runs only when the application starts, so a newly uploaded entity kept varchar(max) and its table was not created on MySQL/MariaDB.
			structDelete(application, "ormTypesAppliedFor");
			if (structKeyExists(server, "galaxieOrmTypesAppliedFor") and isStruct(server.galaxieOrmTypesAppliedFor)) {
				structDelete(server.galaxieOrmTypesAppliedFor, this.rootDirectoryPath);
			}
			structDelete(application, "blogRowsLoaded");
			structDelete(application, "ormHealthChecked");
			applyDatabaseOrmTypes();
			ORMReload();
		}

		// Security: applicationStop() tears down the entire application for every visitor, forcing a full re-init on the next request. Only allow ?appStop=1 to trigger it when an administrator is already logged in (same application.Udf.isLoggedIn() check as above). Unlike URL.init/URL.reinit/URL.reloadOrm, this is not given an installer bypass, since nothing in the install flow ever sends this param. An anonymous request carrying the param is silently ignored.
		if (isDefined("URL.appStop") and canReloadByUrl) {
			/* The home page's address is read before the application stops (2026-12-22): on Lucee getBaseUrl() is empty after
			applicationStop(), so the redirect failed ("invalid url [empty string]", a 503) and the error page wrote it down as a
			failed start in cache/lastStartupError.txt. */
			var homeAfterStop = getBaseUrl();
			if (not len(homeAfterStop)) {
				homeAfterStop = getDirectoryFromPath(cgi.script_name);
			}
			// Stop the application
			applicationStop();
			// Redirect to the home page and the application should start again
			location(url="#homeAfterStop#", addToken=false);
		}

	}

	private void function loadEnvironment() {
		var installedNow = "";

		// Get the CF version.
		application.cfVersion = listGetAt(Server.ColdFusion.ProductVersion, 1, ',');

		// Set the base template path without the /index.cfm. This should something like 'D:\home\gregoryalexander.com\wwwroot\galaxieBlog\'. This function is optimized for performance and you can use 'getRootDirectoryPath(true)' to reset the path
		application.rootDirectoryPath = getRootDirectoryPath();
		// Get the path to the ini file. This should something like D:\home\gregoryalexander.com\wwwroot\galaxieBlog\config\galaxie.ini.cfm We need to get to the site URL and dsn properties stored in the file.
		application.blogIniPath = getBlogIniPath();
		// Set the ini file path as a var
		application.iniFile = expandPath(application.blogIniPath);

		// Get the database vars.
		application.dsn = getDsn();
		application.databaseType = getDatabaseType();
		setSqlBooleans();
		// Was the blog installed
		application.installed = getInstalled();
		/* Debug logs (2026-12-22, multi-site management step 1): logs that are only for chasing one bug, such as
		galaxieBlogPagerNoEntries, are written only with debugLogs=yes under [default] in galaxie.ini.cfm. Off when the key is missing. */
		application.galaxieDebugLogs = false;
		try { application.galaxieDebugLogs = (trim(getProfileString(getBlogIniPath(), "default", "debugLogs")) eq "yes"); } catch (any cfcatch) {}

		// Use the functions to set the siteUrl and baseUrl. The entire site structure is driven by these two vars. These functions are optimized for efficiency.

		// Get the site URL. This is one of the most essential settings as the entire path structure of the blog is based on this
		application.siteUrl = getSiteUrl();
		// The blogHostUrl is the site URL minus the index.cfm.
		application.blogHostUrl = replaceNoCase(getSiteUrl(), '/index.cfm', '');
		// Get the domain. This is needed to append the domain to the media path when sending out images. The mediaPath contains the baseUrl which we will append the domain to to get the path to the email images.
		application.blogDomain = parseUri(application.blogHostUrl).host;

		// The blog's own address at the start of every log line from here on.
		setLogSite();

		// One host only - see redirectToCanonicalHost() above OnRequestStart.
		redirectToCanonicalHost();
		// And get the base URL
		application.baseUrl = getBaseUrl();
		// These are about the site's own pages, not the admin's.
		if (not isAdminRequest()) {
			// ?theme= belongs on the home page only - see moveThemeToHomeOnly() above OnRequestStart.
			moveThemeToHomeOnly();
			// A month archive belongs on the home page, and file probes through index.cfm stop here - see the functions above OnRequestStart.
			moveMonthArchiveToHome();
			stopFileProbes();
		}
		application.baseTemplatePath = getBaseTemplatePath();
		// Set the common component paths
		application.baseProxyUrl = getBaseProxyUrl();
		// Set the base component path by replacing the baseProxyURl forward slashes with dots.
		application.baseComponentPath = getBaseComponentPath();
		// Get the blog owner. This returns the user name who installed the blog and is used on the bio page.
		application.blogOwner = getBlogOwner();

		// 2026-12-09: ORM is set up by the constructor at the top of this file (initOrm), which runs on every request before
		// this one. It was called here a second time, where it can't change anything any more (ColdFusion reads this.ormSettings
		// only when the application starts) and only read the settings file again.

		if (variables.debug) {
			writeOutput("
			getBaseTemplatePath(): #getBaseTemplatePath()#<br/>
			application.rootDirectoryPath: #application.rootDirectoryPath#<br/>
			application.blogIniPath: #application.blogIniPath#<br/>
			-- Installation vars --<br/>
			reinstallIni: #variables.reinstallIni#<br/>
			reinstallDb: #variables.reinstallDb#<br/>
			getInstalled(): #getInstalled()#<br/>");
			// Lucee throws an error here (	Component [galaxie.Application] has no accessible Member with name [ORMINITIALIZED])
			writeOutput("
			this.ormInitialized: ");
			try { writeOutput(this.ormInitialized); } catch (any cfcatch) { writeOutput("false"); }
			writeOutput("<br/>
			getSiteUrl(): #getSiteUrl()#<br/>
			application.siteUrl: #application.siteUrl#<br/>
			application.blogDomain: #application.blogDomain#<br/>
			application.blogHostUrl = #application.blogHostUrl#<br/>
			getBaseUrl(): #getBaseUrl()#<br/>
			-- Database vars --<br/>
			getDatabaseType(): #getDatabaseType()#<br/>
			getDsn(): #getDsn()#<br>
			application.dsn: #application.dsn#<br>
			-- Server vars --<br/>
			serverSupportsWebP(): #serverSupportsWebP()#<br/>
			serverSupportsWoff2(): #serverSupportsWoff2()#<br/>
			");
		}

		// Determine if we need to run the initial 7 part installer.
		if (variables.reinstallIni or (not getInstalled() and not len(getDsn()))) {
			if (variables.debug) { writeOutput("Redirecting to installer/initial/index.cfm?notInstalled<br/>"); }
			// Display the inital welcome screen and get the DSN from the user to create the initial database
			location(url="installer/initial/index.cfm?notInstalled", addToken=false);
		}

		/* After the ORM has been reloaded in order to create the initial database, continue to install the blog by populating the database. The step7Post.cfm template in the install directory has just redirected to the index.cfm page with the init argument. This should populate the user data and redirect to the home page. If we continue processing without populating the database we will have errors here.
		Notes:
		1) when testing, set the installed string to null or false in the ini file and run this from the home page (index.cfm) page
		2) If you're having a too many connections error with MySql, you can break the data insertion into parts by opening up the insertData.cfm template and harcoding the tablesToPopulate variable and only inserting data for a few tables at a time. */
		if ( variables.reinstallDb or ( len(getDsn()) and not len(getInstalled()) or isBoolean(getInstalled()) and not getInstalled() ) ) {
			if (variables.debug) {
				writeOutput("The initial install has been completed. Trying to insert data by including the installer/insertData.cfm template<br/>");
			}
			// A brand new install starts out at the version of the files that were just installed. See the end of applicationInit().
			// Only one request may insert the starter data. The installer's last step can be followed by more than one request at nearly the same time (the browser, or other requests from the new home page), and each of them used to run insertData.cfm before the first had marked the blog as installed. Two runs at once added duplicate rows ("more than one row with the given identifier") and, after insertData.cfm started rewriting galaxie.ini.cfm, a second run read the file while it was being rewritten and saved the administrator with a blank user name (found in the 4.8 install test, 2026-10-12). The second request now waits here and, once the first has finished, finds the blog installed and skips the starter data.
			lock name="galaxieBlogInsertData_#this.name#" type="exclusive" timeout="300" {
				// Checked in this order: the flag set below by the request that inserted the data (in memory, so it can't be stale), then galaxie.ini.cfm. The ini file is read with the same path that insertData.cfm writes it with - ColdFusion caches ini files by the path used to open them, and a check through the expanded path (application.iniFile) still read installed=false after insertData.cfm had written true through application.blogIniPath.
				installedNow = getProfileString(application.blogIniPath, "default", "installed");
				if (variables.reinstallDb or not ((structKeyExists(application, "starterDataInserted") and application.starterDataInserted) or (isBoolean(installedNow) and installedNow))) {
					request.blogJustInstalled = true;
					if (application.databaseType eq "oracle") {
						// Oracle: the ids number themselves before the starter data goes in (DatabaseUpdater.cfc ensureOracleIds).
						createObject("component", len(application.baseProxyUrl ?: "") ? application.baseComponentPath & ".models.DatabaseUpdater" : "models.DatabaseUpdater").init(this.rootDirectoryPath, getBlogIniPath()).ensureOracleIds();
					}
					include "#getBaseUrl()#/installer/insertData.cfm";
					application.starterDataInserted = true;
				} else {
					application.installed = true;
				}
			}
		}

	}

	private void function createServices() {
		var firstBlogRows = "";
		var firstBlogOptionRows = "";
		var blogname = "";

		//****************************************************************************************
		//	Common ORM Db objects to get various blog settings.
		//****************************************************************************************

		// Pointer to Galaxie.cfc, the blog's main component (2026-11-22: it was org/camden/blog/blog.cfc, from Raymond Camden's BlogCFC).
		application.blogCfcUrl = getBaseUrl() & '/models/Galaxie.cfc';
		if (len(application.baseProxyUrl) gt 0) {
			application.blogComponentPath = application.baseComponentPath & ".models.Galaxie";
		} else {
			application.blogComponentPath = "models.Galaxie";
		}

		// The dotted path of the models folder (2026-11-22). Components outside models/ (api/ProxyController.cfc, tools/TestUtility.cfc)
		// can't create a model by its bare name any more, so they put this in front of it.
		application.modelsComponentPath = (len(application.baseProxyUrl) gt 0 ? application.baseComponentPath & "." : "") & "models";

		// Proxy controller
		// Append the base URL with the proxyController. if there is a base url. If the site is installed in the root directory, we don't  want to append a dot to the proxyControllerComponentPath.
		// Set the URL to the new proxy controller. The ProxyController is used to pass data to the blog.cfc and is extensively used in Ajax operations.
		application.proxyControllerUrl = getBaseUrl() & '/api/ProxyController.cfc';
		// The api folder (2026-11-22): what the browser calls is one component per area in it (Posts.cfc, Comments.cfc ...).
		application.apiUrl = getBaseUrl() & '/api';
		application.apiComponentPath = (len(application.baseProxyUrl) gt 0 ? application.baseComponentPath & "." : "") & "api";
		structDelete(application, "apiMethodMap");
		if (len(application.baseProxyUrl) gt 0) {
			application.proxyControllerComponentPath = application.baseComponentPath & ".api.ProxyController";
		} else {
			application.proxyControllerComponentPath = "api.ProxyController";
		}

		// Pointer to the cfJson object. Used to read and prepare json data for our HTML5 widgets
		if (len(application.baseProxyUrl) gt 0) {
			application.cfJsonComponentPath = application.baseComponentPath & ".models.cfJson";
		} else {
			application.cfJsonComponentPath = "models.cfJson";
		}

		// Pointer to the common UDF.
		if (len(application.baseProxyUrl) gt 0) {
			application.udfComponentPath = application.baseComponentPath & ".models.Udf";
		} else {
			application.udfComponentPath = "models.Udf";
		}

		// Perform the same logic for the Image component which is used to perform actions on images. However, we will not instantiate it and will only use this as needed.
		if (len(application.baseProxyUrl) gt 0) {
			application.imageComponentPath = application.baseComponentPath & ".models.Image";
		} else {
			application.imageComponentPath = "models.Image";
		}

		// The default content object is used to suggest the initial HTML when the user is manually changing the design of the page, such as the composite header.
		if (len(application.baseProxyUrl) gt 0) {
			application.defaultContentObjPath = application.baseComponentPath & ".models.DefaultContent";
		} else {
			application.defaultContentObjPath = "models.DefaultContent";
		}

		// The Utils component is used to send out mail and other utility functions.
		if (len(application.baseProxyUrl) gt 0) {
			application.utilsComponentPath = application.baseComponentPath & ".models.Utils";
		} else {
			application.utilsComponentPath = "models.Utils";
		}

		// The StringUtils component is used to peform string formatting, such as an enhanced trim funtion.
		if (len(application.baseProxyUrl) gt 0) {
			application.stringUtilsComponentPath = application.baseComponentPath & ".models.StringUtils";
		} else {
			application.stringUtilsComponentPath = "models.StringUtils";
		}

		// Our HTML Utils component is used to create alternating rows in tables
		if (len(application.baseProxyUrl) gt 0) {
			application.htmlUtilsComponentPath = application.baseComponentPath & ".models.HtmlUtils";
		} else {
			application.htmlUtilsComponentPath = "models.HtmlUtils";
		}

		// The Render.cfc is used to render client side stuff from the database, such as creating the full image path with the proper classes
		if (len(application.baseProxyUrl) gt 0) {
			application.rendererComponentPath = application.baseComponentPath & ".models.Renderer";
		} else {
			application.rendererComponentPath = "models.Renderer";
		}

		// The Moment.cfc is used for dates and sets the blogNow value
		if (len(application.baseProxyUrl) gt 0) {
			application.momentComponentPath = application.baseComponentPath & ".models.Moment";
		} else {
			application.momentComponentPath = "models.Moment";
		}

		// TimeZone.cfc gets and converts date time stamps based upon the time zone. This is used to convert the date stamps if the server resides in a different time zone than the author.
		if (len(application.baseProxyUrl) gt 0) {
			application.timeZoneComponentPath = application.baseComponentPath & ".models.TimeZone";
		} else {
			application.timeZoneComponentPath = "models.TimeZone";
		}

		// JSoup is used to parse and glean data.
		if (len(application.baseProxyUrl) gt 0) {
			application.jsoupComponentPath = application.baseComponentPath & ".models.JSoup";
		} else {
			application.jsoupComponentPath = "models.JSoup";
		}

		// Brings the database up to date after uploading a new version. Run from the administrative site.
		if (len(application.baseProxyUrl) gt 0) {
			application.databaseUpdaterComponentPath = application.baseComponentPath & ".models.DatabaseUpdater";
		} else {
			application.databaseUpdaterComponentPath = "models.DatabaseUpdater";
		}

		/* Reusable dev/test diagnostics and one-off data-repair tools (theme image checks, RSS import, etc.) - see TestUtility.cfc's own header comment. Every method requires a logged-in admin with EditServerSetting.
		It lived in common/cfc from 2026-09-25 (before that common/utilities) and moved to tools/ on 2026-11-22 with the folder layout change. */
		if (len(application.baseProxyUrl) gt 0) {
			application.testUtilityComponentPath = application.baseComponentPath & ".tools.TestUtility";
		} else {
			application.testUtilityComponentPath = "tools.TestUtility";
		}

		// Forms the blog owner builds and places in posts (2026-10-13) - see WebForms.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.webFormsComponentPath = application.baseComponentPath & ".models.WebForms";
		} else {
			application.webFormsComponentPath = "models.WebForms";
		}

		// Where bookings (and later events) happen: in person, online or by phone (2026-10-14) - see Locations.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.locationsComponentPath = application.baseComponentPath & ".models.Locations";
		} else {
			application.locationsComponentPath = "models.Locations";
		}

		// Appointments visitors book: booking types, the owner's hours and the bookings (2026-10-14) - see Bookings.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.bookingsComponentPath = application.baseComponentPath & ".models.Bookings";
		} else {
			application.bookingsComponentPath = "models.Bookings";
		}

		// The blog's payment settings and money formatting: currency, tax, Stripe keys (2026-10-14) - see Payments.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.paymentsComponentPath = application.baseComponentPath & ".models.Payments";
		} else {
			application.paymentsComponentPath = "models.Payments";
		}
		// Member accounts: visitors sign in with an emailed link, no passwords (2026-10-15) - see Members.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.membersComponentPath = application.baseComponentPath & ".models.Members";
		} else {
			application.membersComponentPath = "models.Members";
		}
		// Starting a signed-in administrative session, for every way of signing in (2026-11-13) - see SignIn.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.signInComponentPath = application.baseComponentPath & ".models.SignIn";
		} else {
			application.signInComponentPath = "models.SignIn";
		}
		// Events: a post with event details, its card, calendar links and RSVP (2026-10-15) - see Events.cfc.
		if (len(application.baseProxyUrl) gt 0) {
			application.eventsComponentPath = application.baseComponentPath & ".models.Events";
		} else {
			application.eventsComponentPath = "models.Events";
		}
		if (len(application.baseProxyUrl) gt 0) {
			application.shopComponentPath = application.baseComponentPath & ".models.Shop";
		} else {
			application.shopComponentPath = "models.Shop";
		}

		if (variables.debug) {
			writeOutput("
			application.baseProxyUrl: #application.baseProxyUrl#<br/>
			application.baseComponentPath: #application.baseComponentPath#<br/>
			application.blogComponentPath: #application.blogComponentPath#<br/>
			");
		}

		//****************************************************************************************
		//		Check server mime types.
		//****************************************************************************************

		// Check to see if the server is set up with the webp mime type. If so, we will deliver images via webp, which is a next gen image format.
		application.serverSupportsWebP = serverSupportsWebP();
		// Does the server have the woff2 mime type for woff2 fonts?
		application.serverSupportsWoff2 = serverSupportsWoff2();

		//****************************************************************************************
		//		Load the blog Db Object
		//****************************************************************************************

		/* The Blog and BlogOption rows are read once and kept between requests (2026-12-09), not read on every page view.
		They are read again on the next request after either row is saved (the postUpdate and postInsert functions in
		models/entities/Blog.cfc and BlogOption.cfc remove application.blogRowsLoaded), after ?init, ?reinit or ?reloadOrm,
		and after Blog Updates. request.blogRowsJustLoaded tells loadBlogSettings to copy the settings again. */
		request.blogRowsJustLoaded = false;
		if (not structKeyExists(application, "blogRowsLoaded") or not structKeyExists(application, "BlogDbObj") or not structKeyExists(application, "BlogOptionDbObj")) {
			// Load the Blog Db object (there is only one record in this version)
			application.BlogDbObj = entityLoadByPK("Blog", 1);
			// The Blog row is normally id 1, but SQL Server and MySQL use up ids on failed or rolled back inserts, so a blog whose first install attempt failed can end up with a different id. Use the first row instead. If there is no Blog row at all while galaxie.ini.cfm says the blog is installed (for example the datasource was pointed at a new, empty database after an earlier install attempt), mark the blog as not installed and start the request again so that the starter data is inserted. Without this, the blog failed in blog.cfc's init with 'Element BLOGDBOBJ is undefined' and could not recover without editing galaxie.ini.cfm and restarting the application (found in the 4.8 install test, 2026-10-11).
			if (isNull(application.BlogDbObj)) {
				firstBlogRows = entityLoad("Blog", {}, "BlogId asc", {maxresults=1});
				if (arrayLen(firstBlogRows)) {
					application.BlogDbObj = firstBlogRows[1];
				} else {
					setProfileString(application.iniFile, "default", "installed", false);
					application.installed = false;
					location(url="#getBaseUrl()#/index.cfm", addToken=false);
				}
			}
			// Load the BlogOptions Db Object (there is only one record in this version)
			application.BlogOptionDbObj = entityLoadByPK("BlogOption", 1);
			if (isNull(application.BlogOptionDbObj)) {
				firstBlogOptionRows = entityLoad("BlogOption", {}, "BlogOptionId asc", {maxresults=1});
				if (arrayLen(firstBlogOptionRows)) {
					application.BlogOptionDbObj = firstBlogOptionRows[1];
				}
			}
			application.blogRowsLoaded = now();
			request.blogRowsJustLoaded = true;
		}

		/* Galaxie.cfc and the other components are made ONCE per start of the blog (2026-11-23), not on every request: making
		them (and checking four columns in the database) on every page view cost time on every request, and two visitors at once
		could each replace the other's copy halfway through. A reinit (?init, ?reinit, ?reloadOrm) or a restart makes them again.
		The blog's settings are copied into them again whenever the Blog and BlogOption rows were read again (refreshInstanceData
		below), so a change in Blog Options or Blog Settings still shows on the next page. */
		if (not structKeyExists(application, "galaxieServicesBuilt") or not structKeyExists(application, "blog")) {
			buildServices(blogname = "Default");
			request.blogRowsJustLoaded = true;
		} else if (request.blogRowsJustLoaded) {
			// The same objects as the last request: only the settings from the Blog and BlogOption rows loaded above.
			try {
				application.blog.refreshInstanceData();
			} catch (any refreshError) {
				/* The objects in memory are from older code: new files were uploaded and the blog hasn't been reinitialised yet.
				Make them again now instead of showing an error on every page until someone does. */
				structDelete(application, "galaxieServicesBuilt");
				buildServices(blogname = "Default");
			}
		}
		// What listens to the blog's events: the webhooks, the API's change log and the plugins that are on (2026-11-23). Added once;
		// turning a plugin on or off clears them, and this adds them back. Cheap when nothing was cleared.
		try {
			application.blog.ensureListeners();
		} catch (any listenerError) {}

		//****************************************************************************************
		//		Initialize the application and set core application vars.
		//****************************************************************************************

		// Used to remember the pages we have viewed. Helps keep view count down.
		if (not structKeyExists(session,"viewedpages")) {
			session.viewedpages = structNew();
		}

	}

	private void function buildServices(required string blogname) {
		// Galaxie.cfc and the other components, made once per start of the blog (2026-11-23, see createServices).
		lock name="galaxieBuildServices_#application.applicationName#" type="exclusive" timeout="60" {
			if (not structKeyExists(application, "galaxieServicesBuilt") or not structKeyExists(application, "blog")) {
				/* Notes: the blogname reference here is really important to the underlying logic in this application. Raymond coded this. I assumed that this was just a label, or something else inconsequential. its not. It actually is the first line in the galaxie.ini.cfm file that sets the configuration for the entire application. Unless there is something that I missed, it is essential that you leave this alone.  I am not sure why you should ever edit this, it will break the blog.
				Raymond's comment: "Edit this line if you are not using a default blog", but I am not sure why and when this would ever apply.
				*/
				blogname = "Default";
				/* How much the shared Java heap grew while this site built its components (2026-12-22, multi-site management step 2):
				an estimate of what one site costs, shown by GET /api/v1/index.cfm/status. Garbage collection can make it smaller
				than the truth, and another site starting at the same moment larger. */
				var heapRuntime = "";
				// load and init blog
				application.blog = createObject("component","#application.blogComponentPath#").init(blogname);
				// load the UDF component
				application.Udf = createObject("component","#application.udfComponentPath#");
				// Brings the database up to date after uploading a new version (see DatabaseUpdater.cfc).
				application.databaseUpdater = createObject("component", application.databaseUpdaterComponentPath).init(this.rootDirectoryPath, getBlogIniPath());
				application.webForms = createObject("component", application.webFormsComponentPath).init();
				application.locations = createObject("component", application.locationsComponentPath).init();
				application.bookings = createObject("component", application.bookingsComponentPath).init();
				application.payments = createObject("component", application.paymentsComponentPath).init();
				application.members = createObject("component", application.membersComponentPath).init();
				// Member groups (2026-11-19, members-only step 3): who may read a post limited to groups.
				application.memberGroups = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.MemberGroups" : "models.MemberGroups").init();
				// Who can read a post (2026-11-19, members-only step 1): ORM adds Post.ReadAccess when it starts with the new entity, but getPost
				// selects it at once, so make sure it is there. Adds it only when missing.
				try {
					application.databaseUpdater.ensureColumns("Post", [ { name: "ReadAccess", length: 255 } ]);
					// And the member group a booking type gives (step 7).
					application.databaseUpdater.ensureColumns("BookingType", [ { name: "MemberGroupAccess", length: 50 } ]);
					// And a product (step 8).
					application.databaseUpdater.ensureColumns("Product", [ { name: "MemberGroupAccess", length: 50 } ]);
					// And a form that needs a sign-in (2026-11-19).
					application.databaseUpdater.ensureColumns("WebForm", [ { name: "SendAccess", length: 20 } ]);
				} catch (any cfcatch) {}
				application.signIn = createObject("component", application.signInComponentPath).init();
				application.events = createObject("component", application.eventsComponentPath).init();
				// The shop (2026-10-20): products, cart, orders and downloads, on top of payments.
				application.shop = createObject("component", application.shopComponentPath).init();
				application.galaxieServicesBuilt = now();
				// From the request's start (request.galaxieHeapAtStart, before the application and its ORM were made) to here. Only for
				// the first build after the application starts: a reinit builds the components again, but the ORM is already there.
				if (not structKeyExists(application, "galaxieStartMemory") and val(request.galaxieHeapAtStart ?: -1) gte 0) {
					try {
						heapRuntime = createObject("java", "java.lang.Runtime").getRuntime();
						application.galaxieStartMemory = { mb: max(0, int((heapRuntime.totalMemory() - heapRuntime.freeMemory() - request.galaxieHeapAtStart) / 1048576)), at: now() };
					} catch (any heapError) {}
				}
			}
		}
	}

	private void function loadBlogSettings() {
		var kendoSourceLocation = "";
		var disqusAuthUrl = "";
		var disqusAuthTokenUrl = "";

		// Not signed in, so not an administrator. Per visitor, so on every request (it was further down, 2026-12-09).
		if (not structKeyExists(session,"loggedin")) {
			session.isAdmin = false;
		}

		/* 2026-12-09: everything below copies settings from the Blog and BlogOption rows into the application scope, so it only
		needs to run when those rows were read again (see createServices), after ?init or ?reinit, and while installing. It
		used to run on every request. */
		if (structKeyExists(application, "blogSettingsCopied") and not request.blogRowsJustLoaded and not (isDefined("request.blogJustInstalled") and request.blogJustInstalled) and not isDefined("URL.init") and not isDefined("URL.reinit")) {
			return;
		}

		//****************************************************************************************
		//		JQuery CDN
		//****************************************************************************************

		// Get the jquery CDN path
		application.jQueryCDNPath = application.BlogOptionDbObj.getJQueryCDNPath();

		//****************************************************************************************
		//		Kendo Settings
		//****************************************************************************************

		// 2026-12-22: "Element KENDOCOMMERCIAL is undefined" was seen at the first page after a restart: an applicationStop() in
		// another request (a restart or ?appStop=1) can empty the application scope while this one is starting. So the setting is
		// tested from a local copy below, and a missing value (ORM gives a null for an empty column) is read from the table.
		local.kendoCommercialSetting = application.BlogOptionDbObj.getKendoCommercial();
		if (isNull(local.kendoCommercialSetting) or not isBoolean(local.kendoCommercialSetting)) {
			try {
				local.kendoCommercialRow = queryExecute("SELECT KendoCommercial FROM BlogOption", {}, { datasource: application.dsn, maxrows: 1 });
				local.kendoCommercialSetting = local.kendoCommercialRow.recordCount ? local.kendoCommercialRow.KendoCommercial : "";
			} catch (any kendoSettingError) {
				local.kendoCommercialSetting = "";
			}
			cflog(file="galaxieBlog", type="warning", text=(request.galaxieLogSite ?: "") & "BlogOption.KendoCommercial came back empty from ORM; read from the table: '#local.kendoCommercialSetting#'.");
			if (not isBoolean(local.kendoCommercialSetting)) {
				local.kendoCommercialSetting = false;
			}
		}
		application.kendoCommercial = local.kendoCommercialSetting;
		// Get the path to the Kendo UI folder.
		application.kendoFolderPath = application.BlogOptionDbObj.getKendoFolderPath();
		// When true, public-facing pages (not admin) default to Kendo Core instead of the larger Kendo Professional download, only switching to Professional for a specific post when postNeedsKendoCommercial() (blog.cfc) detects it's actually needed - see includes/templates/core/seoMetaTags.cfm. Admin pages always use kendoCommercial above, regardless of this setting.
		// The column is NULL on databases that were created before this option existed.
		if (isNull(application.BlogOptionDbObj.getDeferKendoCommercialOnPublicSite())) {
			application.deferKendoCommercialOnPublicSite = false;
		} else {
			application.deferKendoCommercialOnPublicSite = application.BlogOptionDbObj.getDeferKendoCommercialOnPublicSite();
		}

		// Kendo version (is Kendo the open source or commercial version?) default on the open source blog, Kendo Core, is true.
		if (local.kendoCommercialSetting) {
			// The location of the commercial Kendo is the application.kendoFolderPath.
			kendoSourceLocation = application.kendoFolderPath;
		} else {
			// Note: this logic is true when the blog owner specifies a Kendo Location in the admin UI
			if (len(application.kendoFolderPath) and !isDefined("URL.init") and !isDefined("URL.reinit")) {
				kendoSourceLocation = application.kendoFolderPath;
			} else {
				// Point to the embedded Kendo Core folder.
				kendoSourceLocation = getBaseUrl() & "/assets/libs/kendoCore/";
			}
		}

		// Kendo library locations
		// Note: we are using an open source version of the Kendo library, Kendo Core. It does not have all of the bells and whistles of the comercial licence of course.
		application.kendoSourceLocation = kendoSourceLocation; // Commercial: /assets/libs/kendo (without getBaseUrl() &). Open source: getBaseUrl() & "/assets/libs/kendoCore"
		application.kendoUiExtendedLocation = getBaseUrl() & "/assets/libs/kendoUiExtended";
		// Note: the original blogCfc came with an older jQuery UI than the one that I am using and it is creating conflicts. We need to have two different jQuery incluedes, one for the administration part of the site, and the newer jquery UI for the new blogCfc.
		application.adminjQueryUiPath = getBaseUrl() & "/includes/jqueryui/jqueryui.js";

		// Mapping Service URL's
		// Map Controller URL's. We are using version 3
		application.azureMapsControllerUrl = 'https://atlas.microsoft.com/sdk/javascript/mapcontrol/3/atlas.min.js';
		application.azureMapsControllerCssUrl = 'https://atlas.microsoft.com/sdk/javascript/mapcontrol/3/atlas.min.css';
		application.azureMapsDirectionsApiUrl = 'https://atlas.microsoft.com/route/directions/json?api-version=1'; // https://atlas.microsoft.com/route/directions/json?api-version=2025-01-01
		// Azure Maps Fuzzy Search URL. We are using version 1 for now
		application.azureMapsFuzzySearchUrl = "https://atlas.microsoft.com/search/fuzzy/json?typeahead=true&api-version=1.0&language=en-US&lon=0&lat=0&view=Auto";
		application.azureMapsSearchUrl = "https://atlas.microsoft.com/search/address/json";
		// Azure Maps Static Marker Cursor. I need to eventually put this in the db
		application.defaultAzureMapsCursor = getBaseUrl() & "/images/mapMarkers/mapMarkerButton.gif";

		// Note: the bing maps URL changes. For example, the orginal URL was https://www.bing.com, however, Bing is now recommending to use https://sdk.virtualearth.net/ instead due to the way that the browser handles cookies.
		application.bingMapsUrl = 'https://sdk.virtualearth.net';

		/* ****************************************************************************************
				Database version
				This may be less than the version indicated in the Blog.cfc template after uploading new files that overwrite the blog version. This is needed to determine if we need to update the database with new information when upgrading versions.
		****************************************************************************************** */

		application.dbBlogVersion = application.BlogDbObj.getBlogVersion();
		// A new install starts at the version of the files that were installed. The seed data that the installer inserts carries an older version number, which would make a brand new blog look like it needs to be updated.
		if (isDefined("request.blogJustInstalled") and request.blogJustInstalled) {
			// Starting at the current version means the update scripts never run, so create the tables that only the update scripts used to create (see DatabaseUpdater.cfc's ensureRawSqlTables).
			application.databaseUpdater.ensureRawSqlTables();
			// And the visitor log's indexes, which ORM doesn't create (2026-10-27). Never stops the install.
			try {
				application.databaseUpdater.ensureLogIndexes();
			} catch (any cfcatch) {}
			application.blog.updateBlogVersion(application.blog.getVersion(), application.blog.getVersionName());
			// Another request may have replaced application.BlogDbObj with its own copy while this one was installing, and Hibernate can't reload an object from another request ("Transient object cannot be reloaded"). Load it again instead.
			try {
				entityReload(application.BlogDbObj);
			} catch (any cfcatch) {
				application.BlogDbObj = entityLoad("Blog", {}, "BlogId asc", {maxresults=1})[1];
			}
			application.dbBlogVersion = application.blog.getVersion();
		}
		/* The indexes the posts, comments, scenes, forms, bookings, shop and members tables need (2026-11-04, owner; see
		DatabaseUpdater.cfc ensureContentIndexes): on a new install and, for a blog that already exists, on its next start. Done
		once; while some of the tables haven't been made yet (they are made when their feature is first used), again on later
		starts until they have their indexes too. Never stops the start. This code runs on every request, so the check is made
		once per application start (application.contentIndexesChecked), not on every page. */
		if (not structKeyExists(application, "contentIndexesChecked") and isBoolean(application.installed ?: "") and application.installed) {
			application.contentIndexesChecked = true;
			// One request at a time (2026-12-22): two first requests after a start could both get here.
			lock name="galaxieBlog.startChecks.#variables.dsn#" type="exclusive" timeout="60" throwOnTimeout="false" {
				// Oracle: the id columns of tables made since the last start number themselves too (DatabaseUpdater.cfc ensureOracleIds).
				if (application.databaseType eq "oracle") {
					application.databaseUpdater.ensureOracleIds();
				}
				try {
					if (application.events.getSetting(0, "contentIndexes", "") neq "1") {
						if (application.databaseUpdater.ensureContentIndexes() eq 0) {
							application.events.setSetting(0, "contentIndexes", "1");
						}
					}
				} catch (any cfcatch) {}
			}
		}
		/* Database steps (2026-12-18, DatabaseUpdater.cfc runSteps): the database changes a build needs, from
		installer/updates/steps/, each run once for this blog and written in the DatabaseStep table. Once per start or reinit,
		before this request's page, so the page already has the columns it reads. Never stops the start: a step that fails is
		written to the galaxieBlog log, shown on Blog Updates, and run again on the next start or reinit. */
		if (not structKeyExists(application, "databaseStepsChecked") and isBoolean(application.installed ?: "") and application.installed) {
			application.databaseStepsChecked = true;
			try {
				application.databaseStepsResult = application.databaseUpdater.runSteps();
			} catch (any cfcatch) {
				application.databaseStepsResult = { "success": false, "message": "The database steps could not be run: #cfcatch.message#", "ran": [], "failed": "", "log": [], "time": now() };
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "runSteps: #cfcatch.message#");
			}
		}
		/* SQL Server: Unicode text columns (2026-12-21, DatabaseUpdater.cfc ensureSqlServerUnicode). Once per start or reinit: only
		does something while a text column is still varchar, at most two minutes a start. Never stops the start. */
		if (not structKeyExists(application, "sqlServerUnicodeChecked") and isBoolean(application.installed ?: "") and application.installed) {
			application.sqlServerUnicodeChecked = true;
			try {
				application.sqlServerUnicodeResult = application.databaseUpdater.ensureSqlServerUnicode();
			} catch (any cfcatch) {
				cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "ensureSqlServerUnicode: #cfcatch.message#");
			}
		}
		/* A page collection with the same address as a page could not be reached: the page won and its menu link opened
		the page (2026-12-08). Move any such collection to a free address, once per application start, like the check above.
		Never stops the start. See PageCollections.cfc fixPageCollectionAliasClashes. */
		if (not structKeyExists(application, "pageCollectionAliasesChecked") and isBoolean(application.installed ?: "") and application.installed) {
			application.pageCollectionAliasesChecked = true;
			lock name="galaxieBlog.startChecks.#variables.dsn#" type="exclusive" timeout="60" throwOnTimeout="false" {
				try {
					application.blog.pageCollections.fixPageCollectionAliasClashes();
				} catch (any cfcatch) {
					cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "fixPageCollectionAliasClashes: #cfcatch.message#");
				}
			}
		}
		/* ****************************************************************************************
				User defined settings.
		****************************************************************************************** */

		// The blog will always use SSL if it is available. You may turn this setting off in the administrative interface.
		application.useSsl = application.BlogOptionDbObj.getUseSsl();

		// Does the blog use URL rewrite rules to hide index.cfm from the URL?
		application.serverRewriteRuleInPlace = application.BlogOptionDbObj.getServerRewriteRuleInPlace();

		// The user can turn off the caching features in order to debug stuff
		application.disableCache = application.BlogOptionDbObj.getDisableCache();
		// When true, the html of the page is minimized before it is sent to the browser (comments and unneeded white space are removed from the html, JavaScript and CSS, see /models/HtmlMinifier.cfc and /includes/templates/core/pageOutput.cfm).
		application.minimizeCode = application.BlogOptionDbObj.getMinimizeCode();

		// Common cache settings
		if (application.disableCache) {
			application.useCache = false;
		} else {
			application.useCache = true;
		}

		// How many posts should show up on the main blog page?
		application.maxEntries = 9; // Used to be application.BlogOptionDbObj.getEntriesPerBlogPage()

		/* Popular Blogs / Related Blogs (popularPosts.cfm) card width. false (default) matches the real post
		cards' responsive width (session.isMobile or showSidebar ? 100% : 31%), so the widget lines up with the
		rest of the page at any viewport. true renders the original fixed 235px narrow-card carousel look instead.
		Hardcoded here for now rather than a BlogOption/admin setting - flip by hand to compare the two looks. */
		application.renderNarrowPopularPostCard = false;


		// Setting to determine whether to defer the scripts and css. This is a hardcoded setting. You should only change this to debug to see if the defer is working, but you should leave this at true as it provides a much better google speed score.
		application.deferScriptsAndCss = true;
		// Gravatars allowed?
		application.gravatarsAllowed = application.BlogOptionDbObj.getAllowGravatar();
		// Do we have comment moderation?
		application.commentModeration = application.BlogOptionDbObj.getBlogModerated();

		// Logging settings. These are new to version 4.5 and I need to test for null vars
		// Determines whether I should log the visitors. This may slow down the performance a tiny bit
		if (len(application.BlogOptionDbObj.getLogVisitors())) {
			application.logVisitors = application.BlogOptionDbObj.getLogVisitors();
		} else {
			application.logVisitors = true;
		}
		// Determines how many months to save the visitor logs. The tables can get full pretty quickly so it's best to lower this if there are any storage problems
		if (len(application.BlogOptionDbObj.getMonthsToRetainVisitorLog())) {
			application.monthsToRetainVisitorLog = application.BlogOptionDbObj.getMonthsToRetainVisitorLog();
		} else {
			// 12 months unless set (owner, 2026-12-18; it was 1): the indexes keep a year of visits fast, and the Statistics summary keeps the charts' history anyway.
			application.monthsToRetainVisitorLog = 12;
		}

		// The admin log saves all logins. This table should not have a lot of records compared to the visitor logs and can be set higher
		if (len(application.BlogOptionDbObj.getMonthsToRetainAdminLog())) {
			application.monthsToRetainAdminLog = application.BlogOptionDbObj.getMonthsToRetainAdminLog();
		} else {
			// 6 months unless set (owner, 2026-12-18; it was 12).
			application.monthsToRetainAdminLog = 6;
		}


		// Emails the blog author (Gregory for now) when errors occur
		if (len(application.BlogOptionDbObj.getSendDiagnostics())) {
			application.sendDiagnostics = application.BlogOptionDbObj.getSendDiagnostics();
		} else {
			application.sendDiagnostics = true;
		}

		// Optional libraries
		// GSAP and scrollMagic allows for animations and parallax effects in the blog entries. don't include by default.
		application.includeGsap = application.BlogOptionDbObj.getIncludeGsap();

		// Determine whether to include the disqus commenting system. If you set this to true, you must also set the optional disqus settings that are right below. Note: this is an application var so that the recentcomments.cfm can access these settings. That template is invoked via a cfmodule tag.
		application.includeDisqus = application.BlogOptionDbObj.getIncludeDisqus();

		// Video player settings. We have several options. Our default player is plyr. It is a full featured HTML5 media player, however, it does not play flash video. This should not be a problem as flash is soon to be depracated. Optionally, we can use the Kendo UI video player if you have a full Kendo license. The original flash player will take over for .flv videos, but will be depracated in 2020.
		application.defaultMediaPlayer = application.BlogOptionDbObj.getDefaultMediaPlayer(); // You can optionally choose 'KendoUiPlayer' if you have the full lisence. However, the Kendo Media player is lacks quite a few plyr features. The Kendo player is useful if you want the video player to take on the theme that you are using.

		// This is Google gtag string and is used for analytics.
		application.googleAnalyticsString = application.BlogOptionDbObj.getGoogleAnalyticsString();

		// The addThis toolbox string changes depending upon the site and the configuration.
		application.addThisToolboxString = application.BlogOptionDbObj.getAddThisToolboxString(); // Typically 'addthis_inline_share_toolbox'

		// The addThis api key is found on the addThis.com site. There is a tutorial how to use this on Gregory's blog.
		application.addThisApiKey = application.BlogOptionDbObj.getAddThisApiKey();

		// Optional Azure Map API (used for Azure Maps)
		// It's null in a database from before the setting existed, and a null would leave the variable undefined and break every page with a map (2026-12-24).
		if (isNull(application.BlogOptionDbObj.getAzureMapsApiKey())) {
			application.azureMapsApiKey = "";
		} else {
			application.azureMapsApiKey = trim(application.BlogOptionDbObj.getAzureMapsApiKey());
		}
		// Optional Bing Map API. This will retire on June 2025
		application.bingMapsApiKey = application.BlogOptionDbObj.getBingMapsApiKey();

		/* ****************************************************************************************
					Optional disqus settings. Set these if you set includeDisqus to true. The first setting is required, the rest are optional settings.
		****************************************************************************************** */

		application.disqusBlogIdentifier = application.BlogOptionDbObj.getDisqusBlogIdentifier(); // Required if you're using Disqus. Note: this is intentionally set as an application var.
		application.disqusApiKey = application.BlogOptionDbObj.getDisqusApiKey(); // Optional if you're using Disqus - if you do not have an API key, leave this blank. Note: this is intentionally set as an application var.
		application.disqusApiSecret = application.BlogOptionDbObj.getDisqusApiSecret(); // Optional if you're using Disqus - if you do not have an API Secret, leave this blank.
		application.disqusAuthTokenKey = application.BlogOptionDbObj.getDisqusAuthTokenKey(); // Optional if you're using Disqus - if you do not have an API Secret, leave this blank.
		disqusAuthUrl = application.BlogOptionDbObj.getDisqusAuthUrl(); // Leave this alone unless you konw what you're doing.
		disqusAuthTokenUrl = application.BlogOptionDbObj.getDisqusAuthTokenUrl(); // Leave this alone unless you konw what you're doing.

		// Facebook Id
		application.facebookAppId = application.BlogOptionDbObj.getFacebookAppId();
		// Twitter Id
		application.twitterAppId = application.BlogOptionDbObj.getTwitterAppId();

		// 10/26/2018 Gregory Alexander added the following parameters to better customize the blog
		// Gregory: Preset the isAdmin session var to false if the user is not logged in. We can infer if the user is not logged in that they are not an admin user. If they are logged in, the login code in the /client/admin/Application.cfm template will set the session.isAdmin to true if all conditions are met (which currently is all of the time if the user is logged in).
		// (session.isAdmin for a visitor who isn't signed in is set at the top of this function.)

		//****************************************************************************************
		//				The following settings are set in the administrator settings page (/admin/).
		//****************************************************************************************

		// The parent site name (that the blog is hosted on). If this param is entered, the home button on the site will take you to the main site name as well as the main blog page. Leave blank if the blog is the main site.
		application.parentSiteName = application.BlogDbObj.getBlogParentSiteName();
		// Specify the parent site link. I am setting this as the parent site URL may be located on a different server and I can't assume that it is just the cgi.Server_Name.
		application.parentSiteLink = application.BlogDbObj.getBlogParentSiteUrl();
		// application.parentSiteLink = urlParts[1] & urlParts[2];

		// Last (2026-12-20): set first, a first request that stopped halfway, or another visitor during the start, left pages without
		// these settings until a reinit.
		application.blogSettingsCopied = now();
	}

	private void function detectDevice() {

		//****************************************************************************************
		//				Mobile device detection
		//****************************************************************************************

		// Gregory updated the device detection code on Feb 6 2019 (from http://detectmobilebrowsers.com/)
		// The literals true and false, not the test's own answer: on Adobe ColdFusion that prints as YES or NO, and pages write session.isMobile into JavaScript.
		if (isMobileUserAgent()) {
			session.isMobile = true;
		} else {
			session.isMobile = false;
		}
		// Determine if the device is a tablet
		if (find("iPad", CGI.HTTP_USER_AGENT) OR (find("Android", CGI.HTTP_USER_AGENT) and not session.isMobile)) {
			session.isTablet = true;
		} else {
			session.isTablet = false;
		}

	}

	// Phones (2026-11-21: one copy of the test, used by detectDevice and adminRequestStart, which each had their own copy).
	private boolean function isMobileUserAgent() output="false" {
		return (reFindNoCase("(android|bb\d+|meego).+mobile|avantgo|bada\/|blackberry|blazer|compal|elaine|fennec|hiptop|iemobile|ip(hone|od)|iris|kindle|lge |maemo|midp|mmp|mobile.+firefox|netfront|opera m(ob|in)i|palm( os)?|phone|p(ixi|re)\/|plucker|pocket|psp|series(4|6)0|symbian|treo|up\.(browser|link)|vodafone|wap|windows ce|xda|xiino",CGI.HTTP_USER_AGENT) GT 0 OR reFindNoCase("1207|6310|6590|3gso|4thp|50[1-6]i|770s|802s|a wa|abac|ac(er|oo|s\-)|ai(ko|rn)|al(av|ca|co)|amoi|an(ex|ny|yw)|aptu|ar(ch|go)|as(te|us)|attw|au(di|\-m|r |s )|avan|be(ck|ll|nq)|bi(lb|rd)|bl(ac|az)|br(e|v)w|bumb|bw\-(n|u)|c55\/|capi|ccwa|cdm\-|cell|chtm|cldc|cmd\-|co(mp|nd)|craw|da(it|ll|ng)|dbte|dc\-s|devi|dica|dmob|do(c|p)o|ds(12|\-d)|el(49|ai)|em(l2|ul)|er(ic|k0)|esl8|ez([4-7]0|os|wa|ze)|fetc|fly(\-|_)|g1 u|g560|gene|gf\-5|g\-mo|go(\.w|od)|gr(ad|un)|haie|hcit|hd\-(m|p|t)|hei\-|hi(pt|ta)|hp( i|ip)|hs\-c|ht(c(\-| |_|a|g|p|s|t)|tp)|hu(aw|tc)|i\-(20|go|ma)|i230|iac( |\-|\/)|ibro|idea|ig01|ikom|im1k|inno|ipaq|iris|ja(t|v)a|jbro|jemu|jigs|kddi|keji|kgt( |\/)|klon|kpt |kwc\-|kyo(c|k)|le(no|xi)|lg( g|\/(k|l|u)|50|54|\-[a-w])|libw|lynx|m1\-w|m3ga|m50\/|ma(te|ui|xo)|mc(01|21|ca)|m\-cr|me(rc|ri)|mi(o8|oa|ts)|mmef|mo(01|02|bi|de|do|t(\-| |o|v)|zz)|mt(50|p1|v )|mwbp|mywa|n10[0-2]|n20[2-3]|n30(0|2)|n50(0|2|5)|n7(0(0|1)|10)|ne((c|m)\-|on|tf|wf|wg|wt)|nok(6|i)|nzph|o2im|op(ti|wv)|oran|owg1|p800|pan(a|d|t)|pdxg|pg(13|\-([1-8]|c))|phil|pire|pl(ay|uc)|pn\-2|po(ck|rt|se)|prox|psio|pt\-g|qa\-a|qc(07|12|21|32|60|\-[2-7]|i\-)|qtek|r380|r600|raks|rim9|ro(ve|zo)|s55\/|sa(ge|ma|mm|ms|ny|va)|sc(01|h\-|oo|p\-)|sdk\/|se(c(\-|0|1)|47|mc|nd|ri)|sgh\-|shar|sie(\-|m)|sk\-0|sl(45|id)|sm(al|ar|b3|it|t5)|so(ft|ny)|sp(01|h\-|v\-|v )|sy(01|mb)|t2(18|50)|t6(00|10|18)|ta(gt|lk)|tcl\-|tdg\-|tel(i|m)|tim\-|t\-mo|to(pl|sh)|ts(70|m\-|m3|m5)|tx\-9|up(\.b|g1|si)|utst|v400|v750|veri|vi(rg|te)|vk(40|5[0-3]|\-v)|vm40|voda|vulc|vx(52|53|60|61|70|80|81|83|85|98)|w3c(\-| )|webc|whit|wi(g |nc|nw)|wmlb|wonu|x700|yas\-|your|zeto|zte\-",Left(CGI.HTTP_USER_AGENT,4)) GT 0);
	}

	//****************************************************************************************
	//				Initialize application vars
	//****************************************************************************************

	// Note: This function is also consumed on the admin settings page in order to get all of the settings
	public boolean function applicationInit() hint="Generates an key to use for encryption. This is a private function only available to other functions on this page." {
		var majorVersion = "";
		var minorVersion = "";
		var cfversion = "";
		var void = "";

		// Do we need to run the installer?
		// Determine if we need to run the installer. Do not run the installer prior to the ORM declaration.
		if (not getInstalled()) {
			/* This is the original ACF location, but it does not work with Lucee
			location(url="installer/initial/index.cfm?notInstalled", addToken=false);
			*/
		}

		// Use Captcha?
		application.useCaptcha = application.BlogOptionDbObj.getUseCaptcha();

		application.serverProduct = getServerProduct();
		/* Whether THIS engine's own cfimage can read/write WebP directly - needs application.serverProduct and
		application.cfVersion (set above/earlier in this same startup sequence), unlike serverSupportsWebP()'s
		HTTP-based check, which doesn't. */
		application.imageEngineSupportsWebP = imageEngineSupportsWebP(true);
		majorVersion = listFirst(Server.coldFusion.productVersion);
		minorVersion = listGetAt(server.coldfusion.productVersion,2,",.");
		cfversion = majorVersion & "." & minorVersion;

		application.isColdFusionMX7 = server.coldFusion.productName is "ColdFusion Server" and cfversion gte 7;

		// used for cache purposes is 60 minutes
		application.timeout = 60*60;

		// Do we allow file browsing in the admin?
		application.filebrowse = true;

		// Do we allow settings in the admin?
		application.settings = true;

		// Finally, do a DSN check
		// We end up throwing away this call, but it should be lightweight
		try {
			void = application.BlogDbObj.getBlogParentSiteName();
		} catch (any cfcatch) {
			writeOutput("
				The DSN is not set up correctly.
				");
			abort;
		}

		// Set the application.init flag to true.
		application.init = true;

		return true;
		// Exit the function.
	}
	//****************************************************************************************
	//			Admin site and database specific ORM files
	//****************************************************************************************

	public boolean function isAdminRequest() output="false"
			hint="Determines if the requested template is in the /admin/ folder (or one of its subfolders). This compares the requested template's location on disk with this component's location on disk rather than looking at the URL, so it works when the blog is in the root directory, in a folder named 'blog', or in any other folder, and it does not depend on anything being configured." {

		var adminDirectory = replace(this.rootDirectoryPath, "\", "/", "all");
		var requestedDirectory = "";
		if (right(adminDirectory, 1) neq "/") {
			adminDirectory = adminDirectory & "/";
		}
		adminDirectory = adminDirectory & "admin/";

		requestedDirectory = replace(getDirectoryFromPath(getBaseTemplatePath()), "\", "/", "all");

		// The requested directory is either the admin directory or is beneath it. The comparison is case insensitive as the file system may or may not be.
		return compareNoCase(left(requestedDirectory, len(adminDirectory)), adminDirectory) eq 0;

	}

	private any function getSignIn() output="false"
			hint="application.signIn (SignIn.cfc, 2026-11-13). Made here when the files were uploaded without a reinit, so the application started before SignIn.cfc existed and signing in or out still works." {
		if (not structKeyExists(application, "signIn")) {
			application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
		}
		return application.signIn;
	}

	private any function getTwoStep() output="false"
			hint="TwoStep.cfc (two-step sign-in, 2026-11-15), made per request. An application.signIn from before encryptText or keyedHash existed (files uploaded without a reinit) is made again." {
		if (not structKeyExists(getSignIn(), "encryptText") or not structKeyExists(getSignIn(), "keyedHash")) {
			application.signIn = createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.SignIn" : "models.SignIn").init();
		}
		return createObject("component", len(application.baseProxyUrl) ? application.baseComponentPath & ".models.TwoStep" : "models.TwoStep").init(application.signIn);
	}

	private void function databaseUpdateGate() output="true"
			hint="After new files are uploaded over an old version of the blog, some of the data that the site needs does not exist until the database update has been run (the new columns are empty). Below a certain database version the pages would raise errors, including the administrative site that holds the update button. In that case, visitors get a 'this site is being updated' page (status 503) and the administrator is sent to admin/update.cfm, which does not depend on the rest of the administrative site. A database at or above the minimum version keeps working until the administrator runs the update, as before." {

		// Raise this when a release needs an update script to run before the site can work. 4.5 is the release that added the IsPage and IsBlogPost columns to the Post table, which the 4.5 update script fills in.
		var minimumDatabaseVersion = "4.5";
		var requestedTemplate = lCase(replace(getBaseTemplatePath(), "\", "/", "all"));

		// The versions are not known on the first request after the application started, or when the blog is not installed yet.
		if (not isDefined("application.dbBlogVersion") or not isDefined("application.blog")) {
			return;
		}
		if (val(application.dbBlogVersion) gte val(minimumDatabaseVersion) or val(application.dbBlogVersion) gte val(application.blog.getVersion())) {
			return;
		}

		// The settings that are read further down in OnRequestStart (for example sendDiagnostics) are not set when the request stops here, but onError and saveErrorLog need them. Give them safe defaults so an error on a gated request is logged and does not hide the real error.
		if (not structKeyExists(application, "sendDiagnostics")) {
			application.sendDiagnostics = false;
		}

		// Always allow the remote component calls (login and the database update itself) and the installer.
		if (right(requestedTemplate, 4) eq ".cfc" or find("/installer/", requestedTemplate)) {
			return;
		}

		if (isAdminRequest()) {
			if (isDefined("application.Udf") and application.Udf.isLoggedIn()) {
				// An administrator (the logon has already been handled) may use the update page, and is sent there from everywhere else.
				if (right(requestedTemplate, 17) neq "/admin/update.cfm") {
					location(url="#getBaseUrl()#/admin/update.cfm", addToken=false);
				}
			} else {
				// Show a simple login form that does not depend on the database or the rest of the site. It posts to the update page, and the logon is handled by adminRequestStart before the update page is run.
				cfheader(name="Cache-Control", value="no-store");
				cfcontent(type="text/html; charset=utf-8", reset="true");
				writeOutput("<!doctype html>
<html lang=""en"">
<head>
	<meta charset=""utf-8"">
	<meta name=""viewport"" content=""width=device-width, initial-scale=1"">
	<meta name=""robots"" content=""noindex"">
	<title>Sign in to update the blog</title>
	<style>body { font-family: Arial, Helvetica, sans-serif; max-width: 360px; margin: 12% auto 0 auto; padding: 0 20px; color: ##333; } input { display: block; width: 100%; box-sizing: border-box; margin: 6px 0 14px 0; padding: 8px; font-size: 16px; } button { font-size: 16px; padding: 8px 18px; cursor: pointer; }</style>
</head>
<body>
	<img src=""#getBaseUrl()#/installer/images/docking.jpg"" alt="""" width=""375"" height=""300"" style=""display:block;max-width:100%;height:auto;margin:0 auto 20px auto;border-radius:6px;"">
	<h2>Sign in to update the blog</h2>
	<p>The blog files are newer than the database, so the database has to be updated before the site can run again.</p>
	<form method=""post"" action=""#getBaseUrl()#/admin/update.cfm"">
		<label for=""userName"">User name</label>
		<input type=""text"" name=""userName"" id=""userName"" autocomplete=""username"" autofocus>
		<label for=""password"">Password</label>
		<input type=""password"" name=""password"" id=""password"" autocomplete=""current-password"">
		<button type=""submit"">Sign in</button>
	</form>
</body>
</html>");
				abort;
			}
		} else {
			cfheader(statuscode="503");
			cfheader(name="Retry-After", value="300");
			cfheader(name="Cache-Control", value="no-store");
			cfcontent(type="text/html; charset=utf-8", reset="true");
			writeOutput("<!doctype html>
<html lang=""en"">
<head>
	<meta charset=""utf-8"">
	<meta name=""viewport"" content=""width=device-width, initial-scale=1"">
	<meta name=""robots"" content=""noindex"">
	<title>This site is being updated</title>
	<style>body { font-family: Arial, Helvetica, sans-serif; text-align: center; margin: 15% 20px 0 20px; color: ##333; } a { color: ##555; }</style>
</head>
<body>
	<img src=""#getBaseUrl()#/installer/images/docking.jpg"" alt="""" width=""375"" height=""300"" style=""display:block;max-width:100%;height:auto;margin:0 auto 20px auto;border-radius:6px;"">
	<h1>This site is being updated</h1>
	<p>Please check back in a few minutes.</p>
	<p><small><a href=""#getBaseUrl()#/admin/update.cfm"" rel=""nofollow"">Administrator sign in</a></small></p>
</body>
</html>");
			abort;
		}

	}

	private void function setSqlBooleans() output="false"
			hint="application.sqlTrue and application.sqlFalse: how a query written in plain SQL says yes and no to a true/false column that ORM made (Post.Remove, Comment.Approved...). 1 and 0 on SQL Server (bit), MySQL and MariaDB (bit and tinyint) and Oracle (number); TRUE and FALSE on PostgreSQL, whose boolean columns can't be compared with a number (2026-12-20). The tables Galaxie makes itself with SQL keep 0 and 1 (SMALLINT on PostgreSQL)." {
		// Read from the ini file when the application doesn't know it yet (the first pages after an installation).
		var databaseType = len(trim(application.databaseType ?: "")) ? trim(application.databaseType) : getIniValue("databaseType");
		var isPostgre = listFindNoCase("postgre,postgres,postgresql", databaseType) gt 0;
		// Apache Derby's booleans are BOOLEAN too (2026-12-21), and it names things in upper case with DATE reserved, as Oracle does.
		var isDerby = listFindNoCase("apacheDerby,derby", databaseType) gt 0;
		application.sqlTrue = isPostgre or isDerby ? "TRUE" : "1";
		application.sqlFalse = isPostgre or isDerby ? "FALSE" : "0";
		// Date and Comment are reserved words on Oracle: there the ORM's columns (and the Comment table) are "DATE" and "COMMENT",
		// in quotes, and a query in plain SQL writes #application.sqlDate# and #application.sqlComment# for them (2026-12-21).
		var isOracle = listFindNoCase("oracle", databaseType) gt 0;
		application.sqlDate = isOracle or isDerby ? '"DATE"' : "Date";
		application.sqlComment = isOracle or isDerby ? '"COMMENT"' : "Comment";
		// "X <> ''" is never true on Oracle, where empty text is NULL: there it is "X IS NOT NULL" (application.sqlNotBlank).
		// Derby too: it refuses to compare a number with '' (Enclosure.MediaId).
		// And Db2 (2026-12-21), for the same reason.
		var isDb2 = listFindNoCase("db2", databaseType) gt 0;
		application.sqlNotBlank = isOracle or isDerby or isDb2 ? "IS NOT NULL" : "<> ''";
		// The day of a timestamp, as "#application.sqlDayStart#x#application.sqlDayEnd#": CAST(x AS DATE), but TRUNC(x) on Oracle, whose DATE keeps the time,
		// and DATE(x) on SQLite, which keeps dates as text (CAST AS DATE would make a number of it).
		var isSqlite = listFindNoCase("sqlite", databaseType) gt 0;
		application.sqlDayStart = isOracle ? "TRUNC(" : (isSqlite ? "DATE(" : "CAST(");
		application.sqlDayEnd = isOracle or isSqlite ? ")" : " AS DATE)";
		// Oracle keeps empty text as NULL: HQL results are given their empty text back (models/OracleEmptyText.cfc).
		// And on Apache Derby and IBM Db2 with Lucee, whose ORM writes an empty CLOB as NULL (2026-12-21).
		var emptyTextIsNull = isOracle or ((isDerby or isDb2) and structKeyExists(server, "lucee"));
		if (emptyTextIsNull) {
			application.emptyTextObj = createObject("component", (application.modelsComponentPath ?: "models") & ".OracleEmptyText").init(getDirectoryFromPath(getCurrentTemplatePath()) & "models/entities/");
		}
		application.oracleEmptyText = emptyTextIsNull;
		application.sqlBooleansFor = databaseType;
	}

	private array function applyDatabaseOrmTypes(boolean always = false hint="Check the entity files even when this server has already done it for this blog (once per start of the blog, see the ORM check in onRequestStart).") output="false"
			hint="Sets the long text columns in the ORM entities to the type that the blog's database uses. The database is the databaseType that the installer saved in the ini file. This runs once for each database type that the application sees, so it costs nothing on normal requests, and it will not write to the file system when the entities are already correct. This also means that copying a new version of the entities over the old ones is not a problem, the columns will be corrected the next time the application starts." {

		// Read the type from the ini file in this folder and not from the application scope, see getIniValue().
		var databaseType = getIniValue("databaseType");
		var databaseOrmTypes = "";
		var baseComponentPath = "";
		var changedFiles = [];

		// The database type is not known until the installer gets to that step
		if (not len(databaseType)) {
			return changedFiles;
		}

		/* 2026-12-09 (profiled on Adobe ColdFusion 2025): this runs in the constructor, before the application scope is bound, so
		a flag in the application scope was never seen here and the entity files were read and checked on every request (about 9 ms).
		The flag is kept in the server scope, by folder, so two blogs on one server each keep their own. ?reloadOrm clears it. */
		if (arguments.always or not (structKeyExists(server, "galaxieOrmTypesAppliedFor") and isStruct(server.galaxieOrmTypesAppliedFor) and (server.galaxieOrmTypesAppliedFor[this.rootDirectoryPath] ?: "") eq databaseType)) {
			// Build the component path from the blog's location, like the other components (application.blogComponentPath and so on). A bare 'models' path is looked up from the web root, and a site that has its own common folder (ie gregoryalexander.com/common) will not find it.
			baseComponentPath = getBaseComponentPath(true);
			if (len(baseComponentPath)) {
				databaseOrmTypes = createObject("component", baseComponentPath & ".models.DatabaseOrmTypes");
			} else {
				databaseOrmTypes = createObject("component", "models.DatabaseOrmTypes");
			}
			changedFiles = databaseOrmTypes.apply(databaseType, this.rootDirectoryPath & "models/entities/");
			lock scope="server" type="exclusive" timeout="5" throwontimeout="false" {
				if (not structKeyExists(server, "galaxieOrmTypesAppliedFor") or not isStruct(server.galaxieOrmTypesAppliedFor)) {
					server.galaxieOrmTypesAppliedFor = {};
				}
				server.galaxieOrmTypesAppliedFor[this.rootDirectoryPath] = databaseType;
			}
		}

		return changedFiles;

	}

	private function adminRequestStart() output="true" hint="The logon and session logic for the administrative site. This was the OnRequestStart function in the admin folder's Application.cfc, which no longer exists. It must be output=true as it displays the login page." {

		//*****************************************************************************************
		//	Mobile Detection
		//*****************************************************************************************

		// This device detection code was updated on Feb 6 2019 (from http://detectmobilebrowsers.com/)
		// true or false, never YES or NO (see detectDevice).
		if (isMobileUserAgent()) {
			session.isMobile = true;
		} else {
			session.isMobile = false;
		}

		//*****************************************************************************************
		//	Logon
		//*****************************************************************************************

		/* Galaxie's sign-in is its own session flag (session.loggedin, application.Udf.isLoggedIn()). ColdFusion's
		cflogin/cflogout/cfloginuser framework that used to wrap it is gone (2026-11-01): it was reset and rebuilt on
		every request, nothing depended on it, and BoxLang doesn't have it. */
			if (isDefined("form.userName") and isDefined("form.password") and len(trim(form.username)) and len(trim(form.password))) {

				// Note: there is no way to reconstruct a password. The only thing you can do is to re-create a the same hashed password if you know the existing password and hash key. If you have access to the code, you *can* however add or 1 eq 1 to the following line to log in and change the password. Just change it back after changing it.
				if (variables.disableAuth or application.blog.users.authenticate(left(trim(form.username),255),left(trim(form.password),50), cgi.remote_addr, cgi.http_User_Agent)) {

					// Two-step sign-in (2026-11-15): with it on, the right password only leads to the code step
					// (includes/templates/login.cfm shows it). TwoStep.cfc signs them in once the code is right.
					if (not variables.disableAuth and getTwoStep().needsCode(form.username)) {
						getTwoStep().startPending(form.username, "password");
					} else if (not variables.disableAuth and getTwoStep().needsSetup(form.username)) {
						// Required by the blog (Sign-in Options) but not set up yet: they set it up now, before the admin site opens.
						getTwoStep().startPending(form.username, "password", true);
					} else {
						// The session values, a new session id and the isAdmin cookie (2026-11-13): SignIn.cfc, shared with the sign-in window.
						getSignIn().startSession(form.username, "password");
					}

				} else {
					// Suggested by Shlomy Gantz to slow down brute force attacks
					createObject("java", "java.lang.Thread").sleep(500);
				}

			} // if (isDefined("form.userName") and isDefined("form.password") and len(trim(form.username)) and len(trim(form.password)))

			// Two-step sign-in's code step (2026-11-15): the code form on the sign-in page posts twoStepCode, or twoStepCancel to start over.
			if (isDefined("form.twoStepCancel")) {
				getTwoStep().cancelPending();
			} else if (isDefined("form.twoStepSetupCode") and len(trim(form.twoStepSetupCode)) and not application.Udf.isLoggedIn()) {
				// The required setup: the first code from their app. Then the page shows their recovery codes.
				request.twoStepResult = getTwoStep().finishPendingSetup(left(trim(form.twoStepSetupCode), 20));
				if (not request.twoStepResult.success) {
					createObject("java", "java.lang.Thread").sleep(500);
				}
			} else if (isDefined("form.twoStepContinue") and not application.Udf.isLoggedIn()) {
				// They've saved their recovery codes: signed in.
				request.twoStepResult = getTwoStep().finishPendingCodes();
			} else if (isDefined("form.twoStepCode") and len(trim(form.twoStepCode)) and not application.Udf.isLoggedIn()) {
				request.twoStepResult = getTwoStep().finishPending(left(trim(form.twoStepCode), 20), isDefined("form.twoStepRemember"));
				if (not request.twoStepResult.success) {
					createObject("java", "java.lang.Thread").sleep(500);
				}
			}

		// Allow the user to logout. All of the administrative session goes, not just the flag (2026-11-13, SignIn.cfc endSession).
		if (isDefined("url.logout") and application.Udf.isLoggedIn()) {
			getSignIn().endSession();
		}

		// If the database is too old for the site to run (see the function), send the administrator to the update page. This has to be done before the login page is shown, as the login page does not run either.
		databaseUpdateGate();
		if (findNoCase("/admin", cgi.script_name) and not application.Udf.isLoggedIn()) {
			setting enablecfoutputonly="false";
			// Here we are using a module instead of a cfinclude as the include would essentially place the login.cfm template, which has identical logic to the other admin templates, which causes errors as there are duplicate functions.
			cfmodule(template="admin/login.cfm");
			abort;
		}

		//*****************************************************************************************
		//	Persist login
		//*****************************************************************************************

		// We need to persist the login. It is not persisted with the changes to the application.
		if (application.Udf.isLoggedIn()) {
			// Set the session var.
			session.loggedin = true;
			// Drop a cookie on this machine to allow administators to preview posts that are not yet released (GA)
			if (not isDefined("cookie.isAdmin")) {
				// Using the cfcookie tag does not work with dynamic vars in the path.
				cookie.isAdmin = { value="true", path="#application.baseUrl#", expires=30 };
			}
		}

	}


	//****************************************************************************************
	//		System Functions
	//		These are written to avoid using the file system again when the variables are already set. Use the reset argument to read the properties from the file.
	//****************************************************************************************

	public string function getServerProduct(reset="false")
			hint="Determines whether the server is using ACF or Lucee. Will return ColdFusion or Lucee" {
		var serverProduct = "";

		if (isDefined("application.serverProduct") and not arguments.reset) {
			serverProduct = application.serverProduct;
		} else {
			serverProduct = server.coldFusion.Productname;
		}

		// Return it
		return serverProduct;

	}

	public string function getRootDirectoryPath(boolean reset=false hint="Set to true to read reset the root path.")
			hint="Get the site's root path. This returns the full path of the root directory. This does not have any dependencies." {
		var rootDirectoryPath = "";

		if (isDefined("application.rootDirectoryPath") and len(application.rootDirectoryPath) and not arguments.reset) {
			rootDirectoryPath = application.rootDirectoryPath;
		} else {
			rootDirectoryPath = this.rootDirectoryPath;
		}

		// Return it
		return rootDirectoryPath;

	}

	private string function getIniValue(required string key) output="false"
			hint="Reads a value from config/galaxie.ini.cfm under the folder of this Application.cfc. Unlike getDsn() and getDatabaseType(), this never looks at the application scope. Use it for the settings that are needed when the ORM is set up in the constructor." {

		try {
			return trim(getProfileString(iniFilePath(), "default", arguments.key));
		} catch (any cfcatch) {
			// The ini file may not be readable yet when first installing the blog.
			return "";
		}
	}

	public string function getBlogIniPath(boolean reset=false hint="Set to true to read reset the path.")
			hint="Get the path to the ini file which stores our constant variables" {
		var blogIniPath = "";

		/* Always worked out again (2026-11-22, one fileExists): a blog that was running when the new files were uploaded still
		has the old org/camden/blog path in the application scope, and anything saved there would be lost. */
		blogIniPath = iniFilePath();

		// Return it
		return blogIniPath;

	}

	private string function iniFilePath() output="false"
			hint="The full path of the blog's settings file, config/galaxie.ini.cfm (2026-11-22). The download doesn't ship that file, so an upload can never overwrite it. When it isn't there yet, it's made here: a copy of the old org/camden/blog/blog.ini.cfm on a blog that already ran an older version, or of config/galaxie.ini.example.cfm on a new one. The old file is left where it was." {
		var iniPath = this.rootDirectoryPath & "config/galaxie.ini.cfm";
		var oldPath = this.rootDirectoryPath & "org/camden/blog/blog.ini.cfm";

		if (not fileExists(iniPath)) {
			lock name="galaxieIniFile_#hash(this.rootDirectoryPath)#" type="exclusive" timeout="10" {
				if (not fileExists(iniPath)) {
					fileCopy(fileExists(oldPath) ? oldPath : this.rootDirectoryPath & "config/galaxie.ini.example.cfm", iniPath);
				}
			}
		}
		return iniPath;
	}

	public string function getSiteUrl(boolean reset=false hint="Set to true to read reset the site url.")
			hint="Get the site's URL. The site URL is the full URL, with the http or https prefix and index.cfm, typed into the form when installing the blog and is also on the blog settings page and looks like so: https://www.gregoryalexander.com/blog/index.cfm" {
		var siteUrl = "";

		// Return the current application.siteUrl if it exists.
		if (isDefined("application.siteUrl") and len(application.siteUrl) and not arguments.reset) {
			siteUrl = application.siteUrl;
		// Get the URL from the ini file.
		} else {
			/* Get the siteUrl from the settings file (config/galaxie.ini.cfm), through getBlogIniPath() (2026-12-23). This read
			application.blogIniPath, which isn't set yet on the first request of a new application, and the CGI URL was used instead:
			on IIS that has the query string, so after the updater's ?reinit=1&reinitKey=... opened a new application first, every
			address and component path had it in them and every page answered 503 (savewoodcreek). */
			try {
				siteUrl = getProfileString(getBlogIniPath(), "default", "blogUrl");
			} catch (any cfcatch) {
				// Only when the settings file can't be read: this request's address, without its query string.
				siteUrl = listFirst(CGI.HTTP_URL, "?");
			}
		}

		// Return it
		return siteUrl;

	}

	public string function getBlogOwner(boolean reset=false hint="Set to true to read reset this var.") hint="This gets the user name of the person who installed the blog. It is used to gather the bio" {
		var owner = "";

		// Return the current application.DSN if it exists.
		/* Trimmed (5.0 install test, 2026-10-25): the shipped galaxie.ini.cfm had "username= ", so a new blog kept a one-space owner
		before the installer wrote the real one, and the Site Wizard couldn't find the owner. */
		if (isDefined("application.blogOwner") and len(trim(application.blogOwner)) and not arguments.reset) {
			owner = trim(application.blogOwner);
		} else {
			try {
				// Get the username from the ini file
				owner = trim(getProfileString(getBlogIniPath(), "default", "username"));
			} catch (any cfcatch) {
				// This should only happen when initially installing the blog.
				owner = "";
			}
		}

		return owner;

	}

	public string function getBaseUrl(boolean reset=false hint="Set to true to read reset the base url.")
			hint="The baseUrl is the URL minus the domain and the script name. It should look something like this '/galaxieBlog'. It must not have the final forward slash at the end. This is used to set the path on nearly everything in the site and it uses the function above to get the base URL. We are using the parseUri function below and getting the relative struct key." {
		var baseUrl = "";
		var cleanedUrl = "";

		// Return the current application.baseUrl if it exists.
		if (isDefined("application.baseUrl") and len(application.baseUrl) and not arguments.reset) {
			baseUrl = application.baseUrl;
		} else {
			// Remove the '/index.cfm' string from the siteUrl
			cleanedUrl = replaceNoCase(getSiteUrl(), "/index.cfm", "");
			// Get the baseUrl from by parsing the URI using the new URL.
			baseUrl = parseUri(cleanedUrl).relative;
		}
		// Return it
		return baseUrl;

	}

	public string function getDsn(boolean reset=false hint="Set to true to read reset this var.") {

		// The dsn stays in the variables scope: initOrm, OnRequestStart and the installer (installer/insertData.cfm) read it.
		// Return the current application.DSN if it exists.
		if (isDefined("application.dsn") and len(application.dsn) and not arguments.reset) {
			variables.dsn = application.dsn;
		} else {
			try {
				// Get the DSN from the ini file
				variables.dsn = getProfileString(getBlogIniPath(), "default", "dsn");
			} catch (any cfcatch) {
				// This should only happen when initially installing the blog.
				variables.dsn = "";
			}
		}

		return variables.dsn; // gregorysBlog

	}

	public string function getDatabaseType(boolean reset=false hint="Set to true to read reset this var.") {
		var databaseType = "";

		// Return the current application.data base type if it exists.
		if (isDefined("application.databaseType") and len(application.databaseType) and not arguments.reset) {
			databaseType = application.databaseType;
		} else if (isDefined("this.ormInitialized") and isDefined("application.BlogDbObj")) {
			// Get the db type from the DB
			databaseType = application.BlogDbObj.getBlogDatabaseType();
		} else {
			// Get the dialect from the ini file
			try {
				databaseType = getProfileString(getBlogIniPath(), "default", "databaseType");
			} catch (any cfcatch) {
				// This should only happen when initially installing the blog.
				databaseType = "";
			}
		}

		return databaseType;

	}

	public string function getInstalled(boolean reset=false hint="Set to true to read reset this var.") {

		// installed stays in the variables scope, as before: when the database's value isn't a yes or no, the last answer is returned.
		// Return the current application.installed if it exists.
		if (isDefined("application.installed") and isBoolean(application.installed) and not arguments.reset) {
			variables.installed = application.installed;
		} else if (isDefined("this.ormInitialized") and isDefined("application.BlogDbObj")) {
			// Get it from the db.
			if (isBoolean(application.BlogDbObj.getBlogInstalled())) {
				variables.installed = application.BlogDbObj.getBlogInstalled();
			}
		} else {
			// Get it from the ini file
			try {
				variables.installed = getProfileString(getBlogIniPath(), "default", "installed");
			} catch (any cfcatch) {
				// This should only happen when initially installing the blog.
				variables.installed = false;
			}
		}

		return variables.installed;

	}

	public string function getBaseProxyUrl(boolean reset=false hint="Set to true to read reset this var.")
			hint="Get the path to the ini file which stores our constant variables" {
		var baseProxyUrl = "";

		if (isDefined("application.baseProxyUrl") and len(application.baseProxyUrl) and not arguments.reset) {
			baseProxyUrl = application.baseProxyUrl;
		} else {
			// Remove the first forward slash in the baseUrl.
			baseProxyUrl = replace(getBaseUrl(true), "/", "", "one");
			// Remove the index.cfm. This may occur when first installing the blog
			baseProxyUrl = replaceNoCase(baseProxyUrl, 'index.cfm', '', 'all');
		}

		return baseProxyUrl;

	}

	public string function getBaseComponentPath(boolean reset=true hint="Set to true to read reset this var.")
			hint="Get the base component path" {
		var baseComponentPath = "";

		if (isDefined("application.baseComponentPath") and len(application.baseComponentPath) and not arguments.reset) {
			baseComponentPath = application.baseComponentPath;
		} else {
			// Set the base component path by replacing the baseProxyURl forward slashes with dots.
			baseComponentPath = replace(getBaseProxyUrl(true), "/", ".", "all");
		}

		return baseComponentPath;

	}

	//****************************************************************************************
	//		Parse the URL. The 3 functions above use this method to parse the URI
	//****************************************************************************************

	private void function updateRobotsTxt() output="false"
			hint="Points the Sitemap line in the blog's robots.txt at this blog's own sitemap. Runs on every reinit, so a fresh install and every update get it." {
		/* Until 5.03 the robots.txt that ships with Galaxie Blog said the sitemap was https://www.gregoryalexander.com/blog/googlesitemap.cfm,
		so every blog installed at the root of its domain sent search engines to that sitemap instead of its own (found on galaxieblog.org,
		2026-11-02). The shipped file now has no Sitemap line, and this adds the blog's own. Only the shipped file is changed: the old
		gregoryalexander.com line is replaced, and a file that still has the "# Galaxie Blog" comment and no Sitemap line gets one. A robots.txt
		the owner wrote is left alone. Crawlers only read robots.txt at the root of a domain, so a blog in a folder (www.example.com/blog/) is
		skipped. A failure is logged and never stops the reinit. */
		var robotsPath = getRootDirectoryPath() & "robots.txt";
		var sitemapLine = "Sitemap: " & application.blogHostUrl & "/googlesitemap.cfm";
		var robotsText = "";
		var newText = "";

		try {
			if (len(reReplace(parseUri(application.blogHostUrl).path, "/+$", "")) or not fileExists(robotsPath)) {
				return;
			}
			robotsText = fileRead(robotsPath, "utf-8");
			newText = reReplaceNoCase(robotsText, "Sitemap:[ \t]*https?://(www\.)?gregoryalexander\.com/blog/googlesitemap\.cfm", sitemapLine, "all");
			if (newText eq robotsText and find("## Galaxie Blog", robotsText) and not reFindNoCase("(^|\n)[ \t]*Sitemap:", robotsText)) {
				newText = reReplace(robotsText, "\s*$", "") & chr(10) & chr(10) & sitemapLine & chr(10);
			}
			if (newText neq robotsText) {
				fileWrite(robotsPath, newText, "utf-8");
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "robots.txt not updated: #cfcatch.message#");
		}

	}

	// parseUri CF v0.2, originally by Steven Levithan: http://stevenlevithan.com. Minor changes by Gregory
	struct function parseUri(string sourceUri="") output="false" hint="Splits any well-formed URI into its components" {

		// Create an array containing the names of each key we will add to the uri struct. Note: removing some of these (such as user and password) may cause the function to provide blank values on other fields
		var uriPartNames = listToArray("source,protocol,authority,userInfo,user,password,host,port,relative,path,directory");
		// Full list: source,protocol,authority,userInfo,user,password,host,port,relative,path,directory,file,query,anchor
		var uriParts = "";
		var uri = structNew();
		var i = 1;

		// If the sourceUri is not passed, use the CGI.HTTP_URL
		if (not len(arguments.sourceUri)) {
			arguments.sourceUri = CGI.HTTP_URL;
		}

		// Get arrays named len and pos, containing the lengths and positions of each URI part (all are optional)
		uriParts = reFind("^(?:(?![^:@]+:[^:@/]*@)([^:/?##.]+):)?(?://)?((?:(([^:@]*):?([^:@]*))?@)?([^:/?##]*)(?::(\d*))?)(((/(?:[^?##](?![^?##/]*\.[^?##/.]+(?:[?##]|$)))*/?)?([^?##/]*))(?:\?([^##]*))?(?:##(.*))?)",
			arguments.sourceUri, 1, true);

		for (i = 1; i lte arrayLen(uriPartNames); i++) {
			/* If the part was found in the source URI...
			- The arrayLen() check is needed to prevent a CF error when sourceUri is empty due to a bug,
			  reFind() does not populate backreferences for zero-length capturing groups when run against an empty string
			  (though it does still populate backreference 0).
			- The pos[i] value check is needed to prevent a CF error when mid() is passed a start value of 0, because of
			  the way reFind() considers an optional capturing group that does not match anything to have a pos of 0. */
			if ((arraylen(uriParts.pos) GT 1) AND (uriParts.pos[i] GT 0)) {
				// Add the part to its corresponding key in the uri struct
				uri[uriPartNames[i]] = mid(arguments.sourceUri, uriParts.pos[i], uriParts.len[i]);
			// Otherwise, set the key value to an empty string
			} else {
				uri[uriPartNames[i]] = "";
			}
		}

		/* Always end directory with a trailing backslash if a path was present in the source URI.
		Note that a trailing backslash is NOT automatically inserted within or appended to the relative or path parts */
		if (len(uri.directory) gt 0) {
			uri.directory = reReplace(uri.directory, "/?$", "/");
		}

		return uri;
	}

	//****************************************************************************************
	//			Determine if the server supports webp images and .woff2 fonts.
	//****************************************************************************************

	// Determine if the server supports webp images and .woff2 fonts.

	// Determine if the webP mime type is set up on the server.
	public boolean function serverSupportsWebP(boolean reset=false hint="Set to true to read reset this var.") output="yes" {
		var webp = false;
		var savedAnswer = "";
		var thisUrl = "";
		var httpResult = "";

		if (isDefined("application.serverSupportsWebP") and not arguments.reset) {
			webp = application.serverSupportsWebP;
		} else {
			/* One request checks at a time, with a timeout (2026-10-26): right after a restart every incoming request ran this self-request at once,
			with no timeout, and under load they waited on each other (gregoryalexander.com hung after restarts; its log showed thousands of these
			calls from the server's own address). The others wait for this answer; if the check fails, the format is assumed to work. */
			lock name="galaxieMimeCheck_webp_#this.name#" type="exclusive" timeout="10" throwontimeout="false" {
			if (isDefined("application.serverSupportsWebP") and not arguments.reset) {
				webp = application.serverSupportsWebP;
			} else {
			/* Saved in galaxie.ini.cfm after the first check (2026-10-26, owner: "can't that only be called during install?"): a server's
			file types don't change on their own, so later starts and reinits read the saved answer and never call the site. To check
			again after changing them, reinit with &recheckServer=1. */
			savedAnswer = "";
			try { savedAnswer = getProfileString(getBlogIniPath(), "default", "serverSupportsWebP"); } catch (any cfcatch) {}
			if (isBoolean(savedAnswer) and not isDefined("url.recheckServer")) {
				webp = savedAnswer;
			} else {
			try {
				if (CGI.Server_Port eq '443') {
					thisUrl = application.blogHostUrl;
				} else {
					// Note: we need to eliminate https from the root URL if it exists. I ran into errors trying this with https (a cryptic certificate error).
					thisUrl = replaceNoCase(application.blogHostUrl, "https", "http");
				}

				// The headerBodyDivider image is a tiny .webp image (around 1k). We are going to read this, and if it was found and the mime type is correct, we will assumed that the mime type is correct. Otherwise, we will determine that the server does not support the webp mime type.
				cfhttp(method="get", url="#trim(thisUrl)#/images/divider/headerBodyDivider.webp", timeout="5", result="httpResult");

				// Was the webp image found?
				if (httpResult.mimeType contains 'webp') {
					webp = true;
				} else if (left(httpResult.statusCode ?: "", 3) eq "200") {
					webp = false;
				} else {
					// No answer in time: the format is assumed to work.
					webp = true;
				}
			} catch (any cfcatch) {
				webp = true;
			}
				try { setProfileString(getBlogIniPath(), "default", "serverSupportsWebP", webp); } catch (any cfcatch) {}
			}
				application.serverSupportsWebP = webp;
			}
			}
		}

		// Return it.
		return webp;
	}

	/* Determine whether THIS CFML engine's own image library (cfimage/imageNew) can read and write WebP
	directly - a different question from serverSupportsWebP() above, which only checks whether the web server
	delivers an existing .webp file with the correct MIME type. Those two can disagree: a web server can have
	the .webp MIME type configured correctly while the CFML engine underneath it still can't process WebP
	through cfimage at all (Adobe ColdFusion 2023 and earlier), which is exactly the case this function exists
	to tell apart. Based on engine name/version rather than an HTTP round trip - Lucee's WebP support arrived in
	its 2.0 image extension, and every Lucee version this codebase actually runs on (6.x, 7.x) is well past
	that, so Lucee always qualifies; ColdFusion needs 2025 or later. */
	public boolean function imageEngineSupportsWebP(boolean reset=false hint="Set to true to recompute this var.") output="false" {
		var webp = false;

		if (isDefined("application.imageEngineSupportsWebP") and not arguments.reset) {
			return application.imageEngineSupportsWebP;
		}

		if (application.serverProduct eq "Lucee") {
			webp = true;
		} else {
			webp = val(application.cfVersion) gte 2025;
		}

		// Return it.
		return webp;
	}

	// Determine if the woff2 mime type is set up on the server.
	public boolean function serverSupportsWoff2(boolean reset=false hint="Set to true to read reset this var.") output="yes" {
		var woff2 = false;
		var savedAnswer = "";
		var httpResult = "";

		if (isDefined("application.serverSupportsWoff2") and not arguments.reset) {
			woff2 = application.serverSupportsWoff2;
		} else {
			/* One request checks at a time, with a timeout (2026-10-26): right after a restart every incoming request ran this self-request at once,
			with no timeout, and under load they waited on each other (gregoryalexander.com hung after restarts; its log showed thousands of these
			calls from the server's own address). The others wait for this answer; a failed check still means no woff2, as before. */
			lock name="galaxieMimeCheck_woff2_#this.name#" type="exclusive" timeout="10" throwontimeout="false" {
			if (isDefined("application.serverSupportsWoff2") and not arguments.reset) {
				woff2 = application.serverSupportsWoff2;
			} else {
			/* Saved in galaxie.ini.cfm after the first check (2026-10-26, owner: "can't that only be called during install?"): a server's
			file types don't change on their own, so later starts and reinits read the saved answer and never call the site. To check
			again after changing them, reinit with &recheckServer=1. */
			savedAnswer = "";
			try { savedAnswer = getProfileString(getBlogIniPath(), "default", "serverSupportsWoff2"); } catch (any cfcatch) {}
			if (isBoolean(savedAnswer) and not isDefined("url.recheckServer")) {
				woff2 = savedAnswer;
			} else {
			try {
				// Try to get a known font
				cfhttp(method="get", url="#getBaseUrl()#/assets/fonts/eras-demi.woff2", timeout="5", result="httpResult");

				// Was the woff2 font found?
				if (httpResult.mimeType contains 'woff2') {
					woff2 = true;
				} else {
					woff2 = false;
				}
			} catch (any cfcatch) {
				woff2 = false;
			}
				try { setProfileString(getBlogIniPath(), "default", "serverSupportsWoff2", woff2); } catch (any cfcatch) {}
			}

				application.serverSupportsWoff2 = woff2;
			}
			}
		}

		// Return it.
		// TODO Hardcoding to false due to memory leak somewhere
		return woff2;
	}

	//****************************************************************************************
	//			Global Error Handling
	//****************************************************************************************

	// A plain 404 for a .cfm or .cfc address that doesn't exist (2026-11-11, owner on the Lucee forum, topic 17744). Scanners ask
	// for made-up pages all day (web shells such as ?cmd=... among them); each one used to go through onError as a "missinginclude"
	// error and land in the Error Log, burying the real problems. Now it's a small not-found page and nothing is logged (the web
	// server's own log still has the request). Real addresses never come here: posts are /index.cfm/... and other pages exist.
	// It doesn't touch the database or the session, so a storm of these costs next to nothing.
	boolean function onMissingTemplate(required string targetPage) output="true" {
		var home = "/";
		// An imported post's old address (eg. WordPress's /2019/05/18/my-post/) comes here on servers that send unknown paths
		// to a missing template rather than to index.cfm: send it on to the post (2026-11-17). Costs nothing on a blog that never
		// imported any.
		try {
			moveOldAddress();
		} catch (any cfcatch) {}
		try {
			if (isDefined("application.blogHostUrl") and len(application.blogHostUrl)) { home = application.blogHostUrl & "/"; }
		} catch (any cfcatch) {}
		cfheader(statuscode="404");
		cfcontent(type="text/html; charset=utf-8", reset="true");
		writeOutput("<!doctype html>
<html lang=""en""><head><meta charset=""utf-8""><meta name=""viewport"" content=""width=device-width, initial-scale=1""><meta name=""robots"" content=""noindex""><title>Page not found</title></head>
<body style=""font-family: sans-serif; margin: 3em auto; max-width: 36em; padding: 0 1em; line-height: 1.5;"">
<h1 style=""font-size: 1.5em;"">Page not found</h1>
<p>There's no page at this address. <a href=""#encodeForHtmlAttribute(home)#"">Go to the home page</a>.</p>
</body></html>");
		return true;
	}

	void function onError(
		// These arguments are required for this to work
		required any exception,
		required string eventName,
		string disable="#disableErrorLogging#",
		string showOnlyCFErrors="true"
	) output="true" {
		var errorOrigin = "";
		var errorLine = "";
		var errorTemplate = "";
		var errorStacktrace = "";
		// These are set below when the url has a .cfm or .cfc extension. They are also used when the error is displayed, and a request for a directory (ie /admin/) does not have an extension.
		var errorEvent = arguments.eventName;
		var errorType = arguments.exception.type ?: '';
		var errorMessage = arguments.exception.message ?: '';
		var errorDetail = arguments.exception.detail ?: '';
		var errorDate = "#dateFormat(now(), 'short')# #timeFormat(now(), 'short')#";
		var errorUrl = "";
		var ipAddress = "";
		var isLockAcquisitionError = false;
		var result = "";
		var loggedError = "";
		var loggedText = "";
		var startupError = "";
		var startupMessage = "";
		/* A short number for this error (2026-12-22, multi-site management step 1), shown on the error page and written on its log
		lines, so the line for the error a visitor reports can be found by searching the log for it. */
		var errorRef = "";
		try { errorRef = uCase(left(hash(createUUID()), 6)); } catch (any cfcatch) {}
		/* Room to finish (2026-10-27): after a request ran out of time, every tag here timed out again, so this handler failed and
		ColdFusion showed its own error page - with the stack trace when Robust Exception Information is on. */
		try { setting requesttimeout="120"; } catch (any cfcatch) {}

		// Preset params that may not exist (they are the var lines above).

		// Always write the error to a ColdFusion log file (galaxieBlogErrors) as well. The error is normally saved to the database by saveErrorLog, which needs the application to be fully started. When that fails, the page only shows the error of the error handler and the real error is lost.
		try {
			loggedError = arguments.exception;
			if (isDefined("arguments.exception.rootCause") and (isStruct(arguments.exception.rootCause) or isObject(arguments.exception.rootCause))) {
				loggedError = arguments.exception.rootCause;
			}
			if (isObject(loggedError)) {
				loggedText = loggedError.toString();
			} else {
				loggedText = (loggedError.type ?: '') & ': ' & (loggedError.message ?: '') & ' ' & (loggedError.detail ?: '');
			}
			if (isDefined("arguments.exception.tagContext") and isArray(arguments.exception.tagContext) and arrayLen(arguments.exception.tagContext)) {
				loggedText = loggedText & ' (' & arguments.exception.tagContext[1].template & ' line ' & arguments.exception.tagContext[1].line & ')';
			}
			cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Error #errorRef# #cgi.script_name# #arguments.eventName#: #loggedText#");
		} catch (any cfcatch) {}

		// The error handler (saveErrorLog) reads application.sendDiagnostics, which is only set further down in OnRequestStart. When an error happens before that (ie while the application is starting after new files were uploaded), the handler would fail on the missing setting and hide the real error, so give it a safe default.
		if (isDefined("application.blog") and not structKeyExists(application, "sendDiagnostics")) {
			application.sendDiagnostics = false;
		}
		// ?startupDebug=1 shows the real error to a signed in administrator, or while the application has not finished starting. Otherwise it is only written to the galaxieBlogErrors log.
		if (isDefined("url.startupDebug") and len(loggedText) and (not structKeyExists(application, "init") or (isDefined("application.Udf") and application.Udf.isLoggedIn()))) {
			writeOutput("<pre>#encodeForHTML(loggedText)#</pre>");
		}

		// Note: application.blog is not defined during the installation process
		if (isDefined("application.blog")) {
			errorUrl = application.blog.getPageUrl();
			ipAddress = application.blog.getIpAddress();

			// Bot/lock-storm throttling, step 1: if this IP is already in a temporary timeout (see recordDatabaseLockError below), stop here - no saveErrorLog call, so no DB write and no email. This is deliberately the very first thing onError does, ahead of even the disable/showOnlyCFErrors branching below, since the whole point is to stop doing extra work (including extra DB round trips) for a visitor whose requests are already causing DB lock errors. Checked again, independently, in visitorTracking.cfm ahead of the normal isVisitorBanned() check, so a timed-out IP is actually blocked from loading pages at all rather than merely having its errors go unlogged.
			if (len(ipAddress) and application.blog.visitors.isTemporarilyTimedOut(ipAddress)) {
				cfheader(statuscode="429");
				cfcontent(type="text/html", reset="true");
				writeOutput("Too many requests. Please try again later.");
				return;
			}

			// Only log errors generated on CF/Lucee pages
			if (errorUrl contains '.cfm' or errorUrl contains '.cfc') {
				errorEvent = arguments.eventName;
				errorType = arguments.exception.type;
				errorMessage = arguments.exception.message;
				errorDetail = arguments.exception.detail;
				// Set the date
				errorDate = "#dateFormat(now(), 'short')# #timeFormat(now(), 'short')#";

				// Get the template and line if available
				if (isDefined("arguments.exception.tagContext") and arrayLen(arguments.exception.tagContext)) {
					errorOrigin = arguments.exception.tagContext[1];
					errorTemplate = errorOrigin.template;
					errorLine = errorOrigin.line;
				}

				// Get the stacktrace
				if (isDefined("arguments.exception.stacktrace")) {
					errorStacktrace = arguments.exception.stacktrace;
				}

				// Bot/lock-storm throttling, step 2: does this look like a Hibernate lock-acquisition error (org.hibernate.exception.LockAcquisitionException - typically "could not extract ResultSet")? These are the errors a bot hammering the site tends to cause once it starts overwhelming the database, so track them per-IP and, once the same IP crosses the threshold within the tracking window, place it into a temporary timeout (application.dbLockTimeoutThreshold/dbLockTimeoutWindowSeconds/dbLockTimeoutDurationMinutes - set in OnRequestStart above). recordDatabaseLockError returns true only on the call that actually triggers a new timeout, so we can note it once in this error's own email rather than on every request.
				isLockAcquisitionError = findNoCase("LockAcquisitionException", errorType & errorMessage & errorDetail) gt 0;
				// Only set here, as before: the "save all errors" branch below needs it (that branch is never used, showOnlyCFErrors is always true).
				var justAppliedTimeout = false;
				if (isLockAcquisitionError and len(ipAddress)) {
					justAppliedTimeout = application.blog.visitors.recordDatabaseLockError(ipAddress);
				}

			} // if (errorUrl contains '.cfm' or errorUrl contains '.cfc')

			if (arguments.disable) {
				writeOutput("
				<h2>An unexpected error occurred.</h2>
				Error #errorRef#<br/>
				An error occurred: #errorUrl#<br/>
				Time: #errorDate#<br/>
				Error Event: #errorEvent#<br/>
				Type: #errorType#<br/>
				Message: #errorMessage#<br/>
				Detail: #errorDetail#<br/>
				Template: #errorTemplate#<br/>
				Line: #errorLine#<br/>
				Stacktrace: #errorStacktrace#<br/>
				");
			} else { // if (arguments.disable)
				writeOutput("
					<h2>An unexpected error occurred.</h2>
					<p>We have sent a copy of this error to technical support.</p>
					<p>Error #errorRef#</p>
				");

				// Preset params that may not exist (errorLine and errorTemplate: the var lines at the top).
				// Set the date
				errorDate = "#dateFormat(now(), 'short')# #timeFormat(now(), 'short')#";

				// Only display errors if the URL contains a .cfm or .cfc extension if showOnlyCFErrors is set to true
				if (arguments.showOnlyCFErrors) {
					if (errorUrl contains '.cfm' or errorUrl contains '.cfc') {
						// Save the error to the database and send an email if this is a new error.
						// (2026-11-21: errorMessage was passed twice, with the same value; script allows it once.)
						result = application.blog.visitors.saveErrorLog(
							errorUrl = errorUrl,
							errorEvent = errorEvent,
							errorType = errorType,
							errorMessage = errorMessage,
							errorDetail = errorDetail,
							errorTemplate = errorTemplate,
							errorStacktrace = errorStacktrace,
							errorDate = errorDate,
							autoTimeoutApplied = justAppliedTimeout
						);
					} // if (errorUrl contains '.cfm' or errorUrl contains '.cfc')
				} else {
					// Save all errors to the database and send an email if this is a new error.
					result = application.blog.visitors.saveErrorLog(
						errorUrl = errorUrl,
						errorEvent = errorEvent,
						errorType = errorType,
						errorMessage = errorMessage,
						errorDetail = errorDetail,
						errorTemplate = errorTemplate,
						errorStacktrace = errorStacktrace,
						errorDate = errorDate,
						autoTimeoutApplied = justAppliedTimeout
					);
				}

			} // if (arguments.disable)

		} else {
			// The application did not start (for example an error in the constructor or in the ORM setup), so there is no blog object to log the error with. Without this branch the page is blank and there is no trace of the error. It is written to the ColdFusion log galaxieBlogStartup, and the details are only shown when the URL has startupDebug=1.
			// Errors in an event handler are wrapped in an 'Event handler exception', the real error is in the root cause.
			startupError = arguments.exception;
			// The root cause is a struct on Lucee and a Java exception object on Adobe ColdFusion.
			try {
				if (isDefined("arguments.exception.rootCause") and (isStruct(arguments.exception.rootCause) or isObject(arguments.exception.rootCause))) {
					startupError = arguments.exception.rootCause;
				}
				if (isObject(startupError)) {
					startupMessage = startupError.toString();
				} else {
					startupMessage = (startupError.type ?: '') & ': ' & (startupError.message ?: '') & ' ' & (startupError.detail ?: '');
				}
			} catch (any cfcatch) {
				startupMessage = (arguments.exception.message ?: '');
			}
			if (isDefined("arguments.exception.tagContext") and isArray(arguments.exception.tagContext) and arrayLen(arguments.exception.tagContext)) {
				startupMessage = startupMessage & ' (' & arguments.exception.tagContext[1].template & ' line ' & arguments.exception.tagContext[1].line & ')';
			}
			cflog(file="galaxieBlogStartup", type="error", text=(request.galaxieLogSite ?: "") & "Error #errorRef# #startupMessage#");
			/* The same error in galaxieBlogErrors too (2026-12-22), the log people look in first, and in a small file the Blog Updates
			page shows (cache/lastStartupError.txt), since the blog's own error log in the database isn't reachable while it can't start. */
			try { cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "Error #errorRef# The blog could not start: #startupMessage#"); } catch (any cfcatch) {}
			try { fileWrite(this.rootDirectoryPath & "cache/lastStartupError.txt", dateTimeFormat(now(), "yyyy-mm-dd HH:nn:ss") & chr(10) & "Error " & errorRef & chr(10) & left(startupMessage, 2000)); } catch (any cfcatch) {}
			try { cfheader(statuscode="503"); } catch (any cfcatch) {}
			writeOutput("<h2>This site is not available right now.</h2><p>Please try again in a few minutes.</p><p>Error #errorRef#</p>");
			if (isDefined("url.startupDebug")) { writeOutput("<pre>#encodeForHTML(startupMessage)#</pre>"); }
		} // if (isDefined("application.blog"))

		// Don't return anything

	}

	function onApplicationEnd(required any ApplicationScope) {
		// Do nothing
	}

}
