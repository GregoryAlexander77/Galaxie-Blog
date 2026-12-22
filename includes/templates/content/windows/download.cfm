<cfsilent>
	<!--- 
********* Content template common logic *********
Note: the following logic should not be cached as each theme may return a different content template and it would overwhelm the cache memory. Instead, I am caching the content output which is the same for most themes. Other than setting the thisTemplate var, this logic is identical for most of the content output templates --->
<cfscript>
	thisTemplate = "downloadWindow";
	// The following logic does not need to be modified and will work with most of the content output templates
	// Reset our display content output var
	displayContentOutputData = false;
	// This template drives the navigation menu and is a unordered HTML list. This template uses the getContentOutputData function to determine the content. It will display custom content that is in the database or use the default code below if no custom code exists
	cfinvoke(component=application.blog.themes, method="getContentOutputData", returnvariable="contentOutputData") {
		cfinvokeargument(name="contentTemplate", value=thisTemplate);
		cfinvokeargument(name="isMobile", value=session.isMobile);
		if (isDefined("URL.optArgs") and len(URL.optArgs)) {
			cfinvokeargument(name="themeRef", value=URL.optArgs);
		}
	}
	// Determine if we should display the data or use the default HTML
	if (len(contentOutputData)) {
		displayContentOutputData = true;
	}
</cfscript>
<!--- ********* End content template logic *********--->

</cfsilent>
				
<cfif displayContentOutputData>
	<!--- Include the content template for the navigation script --->
	<cfoutput>#contentOutputData#</cfoutput>
<cfelse>

	<cfsilent>
	<cfscript>
		if (kendoTheme contains 'material') {
			if (session.isMobile) {
				kendoButtonStyle = "width:90px; font-size:0.55em;";
			} else {
				kendoButtonStyle = "width:125px; font-size:0.70em;";
			}
		} else {
			// cfif kendoTheme contains 'material'
			if (session.isMobile) {
				kendoButtonStyle = "width:90px; font-size:0.75em;";
			} else {
				kendoButtonStyle = "width:125px; font-size:0.875em;";
			}
		}
	</cfscript><!---<cfif kendoTheme contains 'material'>--->
	</cfsilent>

	<cfsilent>
	<!--- The words are in lang/<code>/public.json (5.35), the links and code names here. --->
	<cfscript>
		downloadLinks = {
			license: '<a href="https://www.apache.org/licenses/LICENSE-2.0.html">' & application.blog.t("download.apache") & '</a>',
			repository: '<a title="' & encodeForHtmlAttribute(application.blog.t("download.repository")) & '" href="https://github.com/gregoryalexander77/Galaxie-Blog" target="_blank" rel="noopener">' & application.blog.t("download.repository") & '</a>',
			orm: '<a href="https://www.ortussolutions.com/products/orm-extension">Ortus ORM Extension</a>',
			article: '<a href="https://www.gregoryalexander.com/blog/2026/10/18/coldfusions-october-update-quietly-stopped-my-scheduled-tasks">ColdFusion''s October Update Quietly Stopped My Scheduled Tasks</a>',
			media3: '<a href="https://www.media3.net">Media3.net</a>',
			vivio: '<a href="https://viviotech.net/">VivioTech</a>',
			root: '<a href="http://yourdomain.com/">http://yourdomain.com/</a>',
			folder: '<a href="http://yourdomain.com/blog/">http://yourdomain.com/blog/</a>',
			docs: '<a href="https://galaxieblog.org/installing-galaxie-blog-466">Installing Galaxie Blog</a>',
			contact: '<a href="https://www.gregoryalexander.com/blog/">' & application.blog.t("download.contactWord") & '</a>'
		};
	</cfscript>
	</cfsilent>
	<h2><cfoutput>#application.blog.t("download.license")#</cfoutput></h2>
	<p><cfoutput>#application.blog.t("download.licenseGoverned", {license: downloadLinks.license})#</cfoutput>
	<cfoutput>#application.blog.t("download.licenseTerms")#</cfoutput></p>

	<h2><cfoutput>#application.blog.t("download.getting")#</cfoutput></h2>
	<ol>
		<li><cfoutput>#application.blog.t("download.from", {link: downloadLinks.repository})#</cfoutput></li>
	</ol>

	<button type="button" class="k-button k-primary" style="<cfoutput>#kendoButtonStyle#</cfoutput> width:auto; white-space:nowrap;">
		<i class="fab fa-github" style="color:whitesmoke"></i>&nbsp;&nbsp;<a href="https://github.com/GregoryAlexander77/Galaxie-Blog" style="color:whitesmoke"><cfoutput>#application.blog.t("download.githubProject")#</cfoutput></a>
	</button>

	<h2><cfoutput>#application.blog.t("download.prerequisites")#</cfoutput></h2>
	<ol>
		<li><cfoutput>#application.blog.t("download.needEngine")#</cfoutput>
			<ul>
				<li>&nbsp;<strong>Lucee</strong>
					<ul>
						<li><cfoutput>#application.blog.t("download.luceeTested")#</cfoutput></li>
						<li><cfoutput>#application.blog.t("download.luceePackages", {orm: downloadLinks.orm})#</cfoutput></li>
					</ul>
				</li>
				<li><strong>ColdFusion</strong>
					<ul>
						<li><cfoutput>#application.blog.t("download.cfTested")#</cfoutput></li>
						<li><cfoutput>#application.blog.t("download.cfUpdate", {article: downloadLinks.article})#</cfoutput></li>
						<li><cfoutput>#application.blog.t("download.cfAny")#</cfoutput></li>
						<li><cfoutput>#application.blog.t("download.cfPackages")#</cfoutput></li>
					</ul>
				</li>
				<li><cfoutput>#application.blog.t("download.webServers")#</cfoutput><br><br></li>
			</ul>
		</li>
		<li><cfoutput>#application.blog.t("download.hosting", {media3: downloadLinks.media3, vivio: downloadLinks.vivio})#</cfoutput><br><br></li>
		<li><cfoutput>#application.blog.t("download.upload")#</cfoutput><br>
			<ul>
				<li><cfoutput>#application.blog.t("download.uploadWhere")#</cfoutput></li>
				<li><cfoutput>#application.blog.t("download.uploadTested")#</cfoutput><br><br></li>
			</ul>
		</li>
		<li><span><cfoutput>#application.blog.t("download.needDatabase")#</cfoutput></span><br><br>
			<ul>
				<li>Microsoft SQL Server</li>
				<li>MySQL</li>
				<li>MariaDB</li>
				<li>PostgreSQL<br><br></li>
			</ul>
		</li>
		<li><cfoutput>#application.blog.t("download.createDatabase")#</cfoutput><br><br>
			<ul>
				<li><cfoutput>#application.blog.t("download.createDatabaseHow")#</cfoutput><br><br></li>
			</ul>
		</li>
		<li><cfoutput>#application.blog.t("download.createDsn")#</cfoutput>
			<ol>
				<li><cfoutput>#application.blog.t("download.dsnName", {lucee: "<strong>Lucee</strong>"})#</cfoutput></li>
				<li><cfoutput>#application.blog.t("download.dsnConnections", {lucee: "<strong>Lucee</strong>"})#</cfoutput></li>
			</ol>
		</li>
	</ol>
	<hr>
	<h2 id="mcetoc_1htggj0er4"><a id="woff"></a><cfoutput>#application.blog.t("download.woff")#</cfoutput></h2>
	<p><cfoutput>#application.blog.t("download.woffWhy")#</cfoutput></p>
	<ol>
		<li><cfoutput>#application.blog.t("download.woffType", {extension: ".woff", type: "font/woff"})#</cfoutput></li>
		<li><cfoutput>#application.blog.t("download.woffType", {extension: ".woff2", type: "font/woff2"})#</cfoutput></li>
	</ol>
	<hr>
	<h2 id="mcetoc_1htggj0er5"><strong><a id="install"></a></strong><cfoutput>#application.blog.t("download.installing")#</cfoutput></h2>
	<p><cfoutput>#application.blog.t("download.installSimple")#</cfoutput></p>
	<ol>
		<li><cfoutput>#application.blog.t("download.installOpen")#</cfoutput>
			<ul>
				<li><cfoutput>#application.blog.t("download.installRoot", {url: downloadLinks.root})#</cfoutput></li>
				<li><cfoutput>#application.blog.t("download.installFolder", {url: downloadLinks.folder})#</cfoutput></li>
			</ul>
		</li>
		<li><cfoutput>#application.blog.t("download.installGuide")#</cfoutput></li>
		<li><cfoutput>#application.blog.t("download.installSteps")#</cfoutput></li>
		<li><cfoutput>#application.blog.t("download.installPassword")#</cfoutput></li>
		<li><cfoutput>#application.blog.t("download.installDone")#</cfoutput></li>
		<li><cfoutput>#application.blog.t("download.installNoEntries")#</cfoutput></li>
		<li><cfoutput>#application.blog.t("download.installEmail")#</cfoutput></li>
	</ol>
	<p><cfoutput>#application.blog.t("download.complete", {link: downloadLinks.docs})#</cfoutput></p>
	<p><cfoutput>#application.blog.t("download.issues", {contact: downloadLinks.contact})#</cfoutput></p>

	<!--- The year as text (a space after it), so it isn't written as a number (2 026). --->
	<p><cfoutput>#application.blog.t("download.copyright", {year: toString(year(now())) & " ", name: "Gregory Alexander"})#</cfoutput></p>

	<p><cfoutput>#application.blog.t("download.version", {version: application.blog.getVersion()})#</cfoutput></p>
</cfif>