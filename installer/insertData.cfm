<cfset debug = 0>	
<cfif isDefined("debug") and debug>Running the installer/insertData.cfm template.<br/></cfif>
<!---<cfsilent>--->
<!--- This is consumed from the Application.cfm template after ORM creates the initial database. --->
<!--- Setting this to true will delete data from the tables and reseed the index. Only use in development. This only works with SQL Server. I may use ORM's truncate statement if this causes any issues. --->
<cfscript>
	resetTables = false;
	// Do not keep on running this if the blog is installed
	// Determine if the blog has been installed
	blogInstalled = getProfileString(application.blogIniPath, "default", "installed");
	// With version 4.013.2 we need to update the theme setttings table. The URL to update is /?updateVersion=4.013.2
	if (isDefined("URL.updateVersion") and URL.updateVersion eq '4.013.2') {
		tablesToPopulate = 'theme';
	}
	// You can also use this after a major version and changing the data in the database like so:
	// cfset tablesToPopulate = 'version3_85'
	// You can manually define the tables to populate on the administrator.cfc template for testing purposes.
	if (not isDefined("tablesToPopulate")) {
		if (blogInstalled) {
			// Don't do anything
			tablesToPopulate = 'none';
		} else {
			// Populate the database.
			tablesToPopulate = 'all';
		}
	}
	// Never fill a database that already has a blog in it (2026-10-12). Each section below updates any existing row that it finds instead of adding a new one, so running this against an existing blog's database overwrites that blog's settings, themes and users - which is what happened when a test install was pointed at the datasource of a blog that was already running on the same server. The installer checks the datasource before it gets here (installer/initial/dsnCheck.cfm); this is the last line of defence. The developer-only reinstallDb flag in Application.cfc, used to repair a partially installed database on purpose, is the only exception.
	if (tablesToPopulate eq 'all' and not (isDefined("reinstallDb") and reinstallDb)) {
		existingBlogRows = ormExecuteQuery("SELECT COUNT(*) FROM Blog", true);
		if (val(existingBlogRows) gt 0) {
			throw(type="GalaxieBlog.Installer", message="The Galaxie Blog installer stopped: the database for the datasource '#application.dsn#' already contains a blog, and the installer only installs into a new, empty database. Nothing was changed. Create a new, empty database and a datasource for it, then run the installer again.");
		}
	}
	dir = application.rootDirectoryPath & "/installer/dataFiles/";
	saltAlgorithm = "AES";
	hashAlgorithm = "SHA-512";
</cfscript>
	
<!--- Let's insert the data. First we need to populate the database. --->
	
<!--- ******************************************************************************************
Populate the blog table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'Blog' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM Blog;
			DBCC CHECKIDENT ('[Blog]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getBlog.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfscript>
		cfquery(name="getData", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT BlogId FROM Blog ");
		}
		if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
		// cfdump var="#getData#"
		// Get the blog url from the ini file
		thisBlogUrl = getProfileString(application.blogIniPath, "default", "blogUrl");
		// Get the blog title from the ini file
		thisBlogTitle = getProfileString(application.blogIniPath, "default", "blogTitle");
	</cfscript>

	<!--- Save the records into the table. --->
	<cftransaction>
		<cfscript>
			if (arrayLen(getData) eq 0) {
				BlogDbObj = EntityNew("Blog");
			} else {
				BlogDbObj = EntityLoadByPk("Blog", getData[1]);
			}
		</cfscript>
		<!--- Set blog meta data --->
		<cfoutput query="Data" maxrows="1">
			<!--- Make the name unique. --->
			<cfscript>
				BlogDbObj.setBlogName('GalaxieBlog3_' & BlogDbObj.getBlogId());
				BlogDbObj.setBlogTitle(thisBlogTitle);
				// Empty until the owner writes one (5.0 install test, 2026-10-25): the seed's "Your blog description" went out as the
				// search engines' description of every new blog.
				BlogDbObj.setBlogDescription('');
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
				BlogDbObj.setSaltAlgorithm(saltAlgorithm);
				BlogDbObj.setSaltAlgorithmSize('256');
				BlogDbObj.setHashAlgorithm('SHA-512');
				BlogDbObj.setServiceKeyEncryptionPhrase(generateRandomPhrase());
				BlogDbObj.setBlogVersionName('3.9');
				BlogDbObj.setBlogVersionName('Galaxie Blog 3.9');
				// Installed
				BlogDbObj.setBlogInstalled(true);
				// Date
				BlogDbObj.setDate(now());
				// Save it
				EntitySave(BlogDbObj);
			</cfscript>
		</cfoutput>

	</cftransaction>

	<!--- 2026-09-26: same stale-app-scope-singleton bug found and fixed in ProxyController.cfc's
	saveBlogSettings()/saveBlogOptions() and blog.cfc's updateDb() - this installer script also loads and saves
	its own separate Blog entity instance, distinct from application.BlogDbObj. Refresh it here too so nothing
	later in the same install request (or the same long-lived session before the next app reinit) sees stale
	pre-install values. --->
	<cfscript>
		blogId = BlogDbObj.getBlogId();
		application.BlogDbObj = EntityLoadByPk("Blog", blogId);
		// Member accounts are on for a new blog (2026-10-17, owner); an upgraded blog keeps them off until its owner turns them
		// on. Visitors only see them once the blog's email address is filled in (Members.cfc isEnabled), and Blog Options says so.
		try {
			getMemberSetting = queryExecute("SELECT MemberSettingId FROM MemberSetting WHERE BlogRef = :blogId", { blogId = { value = blogId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			if (not getMemberSetting.recordCount) {
				queryExecute("INSERT INTO MemberSetting (BlogRef, Enabled, RememberDays, Created, Updated)
				VALUES (
					:blogId,
					:p,
					:p2,
					:now,
					:now2
				)", {
					blogId = { value = blogId, cfsqltype = "cf_sql_integer" },
					p = { value = "true", cfsqltype = "cf_sql_bit" },
					p2 = { value = "30", cfsqltype = "cf_sql_integer" },
					now = { value = now(), cfsqltype = "cf_sql_timestamp" },
					now2 = { value = now(), cfsqltype = "cf_sql_timestamp" }
				}, { datasource = application.dsn });
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogInstaller", type="warning", text=(request.galaxieLogSite ?: "") & "Member accounts could not be switched on for the new blog (they can be turned on in Blog Options): #cfcatch.message#");
		}
	</cfscript>

	<cfif isDefined("debug") and debug>Blog Table succesfully populated.<br/></cfif>
</cfif>

				
<!--- ******************************************************************************************
Populate the blog option table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'BlogOption' or tablesToPopulate eq 'all'>		
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM BlogOption;
			DBCC CHECKIDENT ('[BlogOption]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getBlogOption.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->
		
	<!--- Get the useSsl var from the ini file --->
	<cfscript>
		thisUseSsl = getProfileString(application.blogIniPath, "default", "useSsl");
		cfquery(name="getData", dbtype="hql", ormoptions={maxresults=1}) {
			writeOutput(" SELECT BlogOptionId FROM BlogOption ");
		}
		if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
	</cfscript>

	<!--- Save the records into the table. --->
	<cftransaction>
		<cfscript>
			if (arrayLen(getData) eq 0) {
				OptionDbObj = EntityNew("BlogOption");
			} else {
				OptionDbObj = EntityLoadByPk("BlogOption", getData[1]);
			}
		</cfscript>
		<!--- Set blog meta data --->
		<cfoutput query="Data" maxrows="1">

			<cfscript>
				OptionDbObj.setUseSsl(thisUseSsl);
				OptionDbObj.setDeferScriptsAndCss(deferScriptsAndCss);
				OptionDbObj.setMinimizeCode(minimizeCode);
				// Set disable cache to be true when installing
				OptionDbObj.setDisableCache(true);
				OptionDbObj.setKendoCommercial(kendoCommercial);
				OptionDbObj.setIncludeDisqus(includeDisqus);
				// On for every new blog (2026-10-20, owner): scenes need GreenSock, and it only loads on pages with an animation.
				OptionDbObj.setIncludeGsap(true);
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
				// A 5.0 install (2026-10-19): the About and Bio windows use the new owner's own details instead of the built-in text,
				// even before they run the Site Wizard (models/Setup.cfc usesOwnText). Blogs updated from older versions don't
				// have this, so they keep showing what they always have.
				OptionDbObj.setSetupStepsDone("new");
				// Save it
				EntitySave(OptionDbObj);
			</cfscript>
		</cfoutput>

	</cftransaction>

	<!--- 2026-09-26: same stale-app-scope-singleton bug fixed just above for the Blog block (see that comment) -
	refresh application.BlogOptionDbObj too. --->
	<cfscript>
		blogOptionId = OptionDbObj.getBlogOptionId();
		application.BlogOptionDbObj = EntityLoadByPk("BlogOption", blogOptionId);
	</cfscript>

	<cfif isDefined("debug") and debug>Blog Option Table succesfully populated.<br/></cfif>
</cfif>

				
<!--- ******************************************************************************************
Populate the capability table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'Capability' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM Capability;
			DBCC CHECKIDENT ('[Capability]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getCapability.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<cfscript>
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
		</cfscript>

	</cfoutput>

	<cfset CapabilityId = CapabilityDbObj.getCapabilityId()>
		
	<cfif isDefined("debug") and debug>Capability Table succesfully populated.<br/></cfif>	
</cfif>
				
<!--- ******************************************************************************************
Populate the Font table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'Font' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM Font;
			DBCC CHECKIDENT ('[Font]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getFont.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<!--- Save the records into the table. --->
	<cftransaction>
		<cfoutput query="Data">

			<cfscript>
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
			</cfscript>
		</cfoutput>

	</cftransaction>

	<cfset FontId = FontDbObj.getFontId()>
		
	<cfif isDefined("debug") and debug>Font Table succesfully populated.<br/></cfif>
</cfif>	

				
<!--- ******************************************************************************************
Populate the Kendo Theme table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'KendoTheme' or tablesToPopulate eq 'all'>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM KendoTheme;
			DBCC CHECKIDENT ('[KendoTheme]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getKendoTheme.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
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
		</cfscript>

	</cfoutput>

	<cfset KendoThemeId = KendoThemeDbObj.getKendoThemeId()>
		
	<cfif isDefined("debug") and debug>Kendo Theme Table succesfully populated.<br/></cfif>
</cfif>	
			
<!--- ******************************************************************************************
Populate the Map Provider table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'MapProvider' or tablesToPopulate eq 'all'>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM MapProvider;
			DBCC CHECKIDENT ('[MapProvider]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getMapProvider.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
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
				// Set the values.
				MapProviderDbObj.setMapProviderName(mapProvider);
				MapProviderDbObj.setDate(now());
				// Save it
				EntitySave(MapProviderDbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset mapProviderId = MapProviderDbObj.getMapProviderId()>
		
	<cfif isDefined("debug") and debug>Map Provider Table succesfully populated.<br/></cfif>
</cfif>
			
<!--- ******************************************************************************************
Populate the Map Type table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'MapType' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM MapType;
			DBCC CHECKIDENT ('[MapType]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getMapType.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				// The alias makes Hibernate 6 (BoxLang) read MapType as the property, not the entity (2026-12-10).
				cfquery(name="getData", dbtype="hql") {
					writeOutput(" SELECT mt.MapTypeId FROM MapType mt WHERE mt.MapTypeName = ");
					cfqueryparam(value=trim(mapType), cfsqltype="varchar");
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
				// Trimmed: getMapType.txt once had a line break in front of satellite_road_labels, so the lookup above never matched it and every install added a duplicate map type (found 2026-10-12).
				MapTypeDbObj.setMapTypeName(trim(mapType));
				// MapProviderRef is a plain int column, not a many-to-one relation - pass the id, not the object
				MapTypeDbObj.setMapProviderRef(MapProviderObj.getMapProviderId());
				MapTypeDbObj.setDate(now());
				// Save it
				EntitySave(MapTypeDbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset mapTypeId = MapTypeDbObj.getMapTypeId()>
		
	<cfif isDefined("debug") and debug>Map Type Table succesfully populated.<br/></cfif>
</cfif>
			
<!--- ******************************************************************************************
Populate the Media Type table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'MediaType' or tablesToPopulate eq 'all'>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM MediaType;
			DBCC CHECKIDENT ('[MediaType]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getMediaType.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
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
		</cfscript>

	</cfoutput>

	<cfset mediaTypeId = MediaTypeDbObj.getMediaTypeId()>
		
	<cfif isDefined("debug") and debug>Media Type Table succesfully populated.<br/></cfif>
</cfif>
		
<!--- ******************************************************************************************
Populate the Mime Type table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'MimeType' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM MimeType;
			DBCC CHECKIDENT ('[MimeType]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getMimeType.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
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
		</cfscript>

	</cfoutput>

	<cfset mimeTypeId = MimeTypeDbObj.getMimeTypeId()>
		
	<cfif isDefined("debug") and debug>Mime Type Table succesfully populated.<br/></cfif>
</cfif>	

				
<!--- ******************************************************************************************
Populate the Role table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'Role' or tablesToPopulate eq 'all'>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM Role;
			DBCC CHECKIDENT ('[Role]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getRole.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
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
				// Set the values.
				RoleDbObj.setBlogRef(BlogDbObj);
				RoleDbObj.setRoleUuid(roleUuid);
				RoleDbObj.setRoleName(roleName);
				RoleDbObj.setDescription(description);
				RoleDbObj.setDate(now());
				// Save it
				EntitySave(RoleDbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset roleId = RoleDbObj.getRoleId()>
		
	<cfif isDefined("debug") and debug>Role Table succesfully populated.<br/></cfif>
</cfif>	

				
<!--- ******************************************************************************************
Populate the Role Capability table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'RoleCapability' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM RoleCapability;
			DBCC CHECKIDENT ('[RoleCapability]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getRoleCapability.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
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
				// Set the values.
				RoleCapabilityDbObj.setBlogRef(BlogDbObj);
				RoleCapabilityDbObj.setRoleRef(RoleDbObj);
				RoleCapabilityDbObj.setCapabilityRef(CapabilityDbObj);
				RoleCapabilityDbObj.setDate(now());
				// Save it
				EntitySave(RoleCapabilityDbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset roleCapabilityId = RoleCapabilityDbObj.getRoleCapabilityId()>
		
	<cfif isDefined("debug") and debug>Role Capability Table succesfully populated.<br/></cfif>
</cfif>	

				
<!--- ******************************************************************************************
Populate the Theme and Theme Setting tables at the same time. This one is tricky...
********************************************************************************************--->
<cfif tablesToPopulate eq 'Theme' or tablesToPopulate eq 'all'>	
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM Theme;
			DBCC CHECKIDENT ('[Theme]', RESEED, 0);
			DELETE FROM ThemeSetting;
			DBCC CHECKIDENT ('[ThemeSetting]', RESEED, 0);", {});
		}
		// Get the theme data stored in the ini file.
		themeFileName = "getTheme.txt";
		cffile(action="read", file="#dir##themeFileName#", variable="ThemeQueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #ThemeQueryObj# output = "ThemeData">
	<!---<cfdump var="#ThemeData#">--->

	<!--- Now get the theme setting data stored in the ini file. --->
	<cfscript>
		themeSettingFileName = "getThemeSetting.txt";
		cffile(action="read", file="#dir##themeSettingFileName#", variable="ThemeSettingQueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #ThemeSettingQueryObj# output = "ThemeSettingData">
	<!---<cfdump var="#ThemeSettingData#">--->

	<!--- The Theme and ThemeSetting must have the same number of records. We can use the Theme query object to drive the query. --->
	<cfoutput query="ThemeData">

		<!--- Save the records into the table. --->
		<cfscript>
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
				// Set the values.
				ThemeDbObj.setBlogRef(BlogDbObj);
				ThemeDbObj.setKendoThemeRef(KendoThemeDbObj);
				// Save the theme setting.
				ThemeDbObj.setThemeSettingRef(ThemeSettingDbObj);
				ThemeDbObj.setThemeAlias(themeAlias);
				ThemeDbObj.setThemeGenre(themeGenre);
				// A new blog starts on Abstract Blue (owner, 2026-10-25): with no theme chosen, the site showed one theme and the Site
				// Wizard highlighted another.
				ThemeDbObj.setSelectedTheme(themeName eq "Abstract Blue" ? 1 : 0);
				// And set UseTheme to true
				ThemeDbObj.setUseTheme(1);
				ThemeDbObj.setThemeName(themeName);
				ThemeDbObj.setDarkTheme(darkTheme);
				ThemeDbObj.setDate(now());
				// Now set the values for the Theme Setting table.
				// Determine if we are going to use webp.
				if (isDefined("application.serverSupportsWebP") and application.serverSupportsWebP) {
					blogBackgroundImage = getThemeSettingByTheme.BlogBackgroundImage;
					blogBackgroundImageMobile = getThemeSettingByTheme.BlogBackgroundImageMobile;
					headerBackgroundImage = getThemeSettingByTheme.HeaderBackgroundImage;
					defaultLogoImageForSocialMediaShare = getThemeSettingByTheme.DefaultLogoImageForSocialMediaShare;
					menuBackgroundImage = getThemeSettingByTheme.MenuBackgroundImage;
					footerImage = getThemeSettingByTheme.FooterImage;
					if (blogBackgroundImage contains '.png') {
						blogBackgroundImage = replaceNoCase(blogBackgroundImage, '.png', '.webp');
					} else if (blogBackgroundImage contains '.jpg') {
						blogBackgroundImage = replaceNoCase(blogBackgroundImage, '.jpg', '.webp');
					}
					if (blogBackgroundImageMobile contains '.png') {
						blogBackgroundImageMobile = replaceNoCase(blogBackgroundImageMobile, '.png', '.webp');
					} else if (blogBackgroundImageMobile contains '.jpg') {
						blogBackgroundImageMobile = replaceNoCase(blogBackgroundImageMobile, '.jpg', '.webp');
					}
					if (HeaderBackgroundImage contains '.png') {
						HeaderBackgroundImage = replaceNoCase(HeaderBackgroundImage, '.png', '.webp');
					} else if (HeaderBackgroundImage contains '.jpg') {
						HeaderBackgroundImage = replaceNoCase(HeaderBackgroundImage, '.jpg', '.webp');
					}
					if (defaultLogoImageForSocialMediaShare contains '.png') {
						defaultLogoImageForSocialMediaShare = replaceNoCase(defaultLogoImageForSocialMediaShare, '.png', '.webp');
					} else if (defaultLogoImageForSocialMediaShare contains '.jpg') {
						defaultLogoImageForSocialMediaShare = replaceNoCase(defaultLogoImageForSocialMediaShare, '.jpg', '.webp');
					}
					if (menuBackgroundImage contains '.png') {
						menuBackgroundImage = replaceNoCase(menuBackgroundImage, '.png', '.webp');
					} else if (menuBackgroundImage contains '.jpg') {
						menuBackgroundImage = replaceNoCase(menuBackgroundImage, '.jpg', '.webp');
					}
					if (footerImage contains '.png') {
						footerImage = replaceNoCase(footerImage, '.png', '.webp');
					} else if (footerImage contains '.jpg') {
						footerImage = replaceNoCase(footerImage, '.jpg', '.webp');
					}
				} else {
					blogBackgroundImage = getThemeSettingByTheme.BlogBackgroundImage;
					blogBackgroundImageMobile = getThemeSettingByTheme.BlogBackgroundImageMobile;
					headerBackgroundImage = getThemeSettingByTheme.HeaderBackgroundImage;
					defaultLogoImageForSocialMediaShare = getThemeSettingByTheme.DefaultLogoImageForSocialMediaShare;
					menuBackgroundImage = getThemeSettingByTheme.MenuBackgroundImage;
					footerImage = getThemeSettingByTheme.FooterImage;
				}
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
				ThemeSettingDbObj.setBlogBackgroundImage(blogBackgroundImage);
				ThemeSettingDbObj.setBlogBackgroundImageMobile(blogBackgroundImageMobile);
				ThemeSettingDbObj.setIncludeBackgroundImages(getThemeSettingByTheme.IncludeBackgroundImages);
				ThemeSettingDbObj.setBlogBackgroundImageRepeat(getThemeSettingByTheme.BlogBackgroundImageRepeat);
				ThemeSettingDbObj.setBlogBackgroundImagePosition(getThemeSettingByTheme.BlogBackgroundImagePosition);
				ThemeSettingDbObj.setBlogBackgroundColor(getThemeSettingByTheme.BlogBackgroundColor);
				ThemeSettingDbObj.setStretchHeaderAcrossPage(getThemeSettingByTheme.StretchHeaderAcrossPage);
				ThemeSettingDbObj.setHeaderBackgroundImage(headerBackgroundImage);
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
				ThemeSettingDbObj.setDefaultLogoImageForSocialMediaShare(defaultLogoImageForSocialMediaShare);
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
				ThemeSettingDbObj.setFooterImage(footerImage);
				// For distribution, set the WebPImagesIncluded to false otherwise they will have to upload webp versions of any new background images. I'll add a better interface to handle this in the next version.
				ThemeSettingDbObj.setWebPImagesIncluded(false);
				ThemeSettingDbObj.setDate(now());
				// Save the theme setting
				EntitySave(ThemeSettingDbObj);
				// Save the theme
				EntitySave(ThemeDbObj);
			}
		</cfscript>

	</cfoutput>
	<cfscript>
		themeId = ThemeDbObj.getThemeId();
		themeSettingId = ThemeSettingDbObj.getThemeSettingId();
	</cfscript> 
		
	<cfif isDefined("debug") and debug>Theme Setting Table succesfully populated.<br/></cfif>
</cfif>

		
<!--- ******************************************************************************************
Populate the User table using the form values sent in
********************************************************************************************--->
<cfif tablesToPopulate eq 'User' or tablesToPopulate eq 'all'>
	<cfscript>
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
		// Never save the administrator with a blank user name or password - nobody could log in. This happened when a second, simultaneous run of this template read galaxie.ini.cfm while it was being rewritten (2026-10-12; Application.cfc now lets only one request run this template).
		if (not len(trim(userName)) or not len(password)) {
			throw(type="GalaxieBlog.Installer", message="The Galaxie Blog installer stopped: the user name or password from the profile step could not be read from galaxie.ini.cfm, so the administrator was not saved. Run the installer's profile step again.");
		}
		salt = generateSecretKey("AES", 256);
		uuid = createUUID();
	</cfscript>
		
	<cfif isDefined("debug") and debug>Captured profile information.<br/></cfif>
			
	<!--- Use a transaction --->
	<cftransaction>
		<!--- ******************** Save the user ******************** --->
		<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
		<cfscript>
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
		</cfscript>
			
		<cfif isDefined("debug") and debug>User Table succesfully populated.<br/></cfif>

		<!--- ******************** Save the user role ******************** --->
			
		<!--- When inserting the original data, always load the administrator role --->
		<cfscript>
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
		</cfscript>

	</cftransaction>

</cfif>

<!--- ******************************************************************************************
Populate the Content Template Type table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'ContentTemplateType' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating ContentTemplateType</cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM ContentTemplateType;
			DBCC CHECKIDENT ('[ContentTemplateType]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getContentTemplateType.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				// The alias makes Hibernate 6 (BoxLang) read ContentTemplateType as the property, not the entity (2026-12-10).
				cfquery(name="getData", dbtype="hql") {
					writeOutput(" SELECT ctt.ContentTemplateTypeId FROM ContentTemplateType ctt
						WHERE ctt.ContentTemplateTypeName = ");
					cfqueryparam(value=contentTemplateType, cfsqltype="varchar");
				}
				if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
				// cfdump var="#getData#"
				// Load the object
				if (arrayLen(getData) eq 0) {
					DbObj = EntityNew("ContentTemplateType");
				} else {
					DbObj = EntityLoadByPk("ContentTemplateType", getData[1]);
				}
				// cfdump var="#DbObj#"
				// Set the values.
				DbObj.setContentTemplateTypeName(contentTemplateType);
				DbObj.setContentTemplateTypeDesc(contentTemplateTypeDesc);
				DbObj.setDate(now());
				// Save it
				EntitySave(DbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset contentTemplateTypeId = DbObj.getContentTemplateTypeId()>
	<cfif isDefined("debug") and debug>Content template type Table succesfully populated.<br/></cfif>
</cfif>	

<!--- ******************************************************************************************
Populate the Content Template table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'ContentTemplate' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating ContentTemplate</cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM ContentTemplate;
			DBCC CHECKIDENT ('[ContentTemplate]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getContentTemplate.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				cfquery(name="getData", dbtype="hql") {
					writeOutput(" SELECT ContentTemplateId FROM ContentTemplate
						WHERE ContentTemplateName = ");
					cfqueryparam(value=contentTemplateName, cfsqltype="varchar");
				}
				if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
				// cfdump var="#getData#"
				// Load the object
				if (arrayLen(getData) eq 0) {
					DbObj = EntityNew("ContentTemplate");
				} else {
					DbObj = EntityLoadByPk("ContentTemplate", getData[1]);
				}
				// cfdump var="#DbObj#"
				// Get the content template type
				contentTemplateTypeDbObj = entityLoadByPk("ContentTemplateType", contentTemplateTypeRef);
				// Set the values.
				DbObj.setContentTemplateTypeRef(contentTemplateTypeDbObj);
				DbObj.setContentTemplateDesc(contentTemplateDesc);
				DbObj.setParentTemplatePath(parentTemplatePath);
				DbObj.setContentTemplateName(contentTemplateName);
				DbObj.setContentTemplatePath(contentTemplatePath);
				DbObj.setContentTemplateUrl(contentTemplateUrl);
				DbObj.setCustomOutput(false);
				DbObj.setActive(true);
				DbObj.setDate(now());
				// Save it
				EntitySave(DbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset contentTemplateType = DbObj.getContentTemplateId()>
	<cfif isDefined("debug") and debug>Content template Table succesfully populated.<br/></cfif>
</cfif>

<!--- ******************************************************************************************
Populate the Content Zone table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'ContentZone' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating ContentZone</cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM ContentZone;
			DBCC CHECKIDENT ('[ContentZone]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getContentZone.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
	<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				cfquery(name="getData", dbtype="hql") {
					writeOutput(" SELECT ContentZoneId FROM ContentZone
						WHERE ContentZoneName = ");
					cfqueryparam(value=ContentZoneName, cfsqltype="varchar");
				}
				if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
				// cfdump var="#getData#"
				// Load the object
				if (arrayLen(getData) eq 0) {
					DbObj = EntityNew("ContentZone");
				} else {
					DbObj = EntityLoadByPk("ContentZone", getData[1]);
				}
				// cfdump var="#DbObj#"
				// Set the values.
				DbObj.setBlogRef(BlogDbObj);
				DbObj.setContentZoneName(contentZoneName);
				DbObj.setContentZoneDesc(contentZoneDesc);
				DbObj.setDefaultZone(defaultZone);
				DbObj.setDate(now());
				// Save it
				EntitySave(DbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset contentZoneId = DbObj.getContentZoneId()>
	<cfif isDefined("debug") and debug>Content Zone Table succesfully populated.<br/></cfif>
</cfif>	

<!--- ******************************************************************************************
Populate the Content Template Content Zone table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'ContentTemplateContentZone' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating ContentTemplateContentZone</cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM ContentTemplateContentZone;
			DBCC CHECKIDENT ('[ContentTemplateContentZone]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getContentTemplateContentZone.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				if (isNumeric(contentTemplateRef) and isNumeric(contentZoneRef)) {
					// Load both the content template and content zone objects
					ContentTemplateDbObj = entityLoadByPK('ContentTemplate', contentTemplateRef);
					ContentZoneDbObj = entityLoadByPK('ContentZone', contentZoneRef);
					cfquery(name="getData", dbtype="hql") {
						writeOutput(" SELECT ContentTemplateContentZoneId FROM ContentTemplateContentZone as ContentTemplateContentZone
							WHERE ContentTemplateContentZone.ContentTemplateRef.ContentTemplateId = #contentTemplateRef#
							AND ContentTemplateContentZone.ContentZoneRef.ContentZoneId = #contentZoneRef# ");
					}
					if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
					// cfdump var="#getData#"
					// Load the object
					if (arrayLen(getData) eq 0) {
						DbObj = EntityNew("ContentTemplateContentZone");
					} else {
						DbObj = EntityLoadByPk("ContentTemplateContentZone", getData[1]);
					}
					// cfdump var="#DbObj#"
					// Set the values.
					DbObj.setContentTemplateRef(ContentTemplateDbObj);
					DbObj.setContentZoneRef(ContentZoneDbObj);
					DbObj.setDate(now());
					// Save it
					EntitySave(DbObj);
				}
				// cfif isNumeric(contentTemplateRef) and isNumeric(contentZoneRef)
			}
		</cfscript>

	</cfoutput>

	<cfset contentTemplateContentZoneId = DbObj.getContentTemplateContentZoneId()>
	<cfif isDefined("debug") and debug>Content Tempate Content Zone Table succesfully populated.<br/></cfif>
</cfif>

<!--- ******************************************************************************************
Populate the Page Type table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'PageType' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating PageType</cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM PageType;
			DBCC CHECKIDENT ('[PageType]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getPageType.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
	<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				cfquery(name="getData", dbtype="hql") {
					writeOutput(" SELECT PageTypeId FROM PageType
						WHERE PageTypeName = ");
					cfqueryparam(value=pageTypeName, cfsqltype="varchar");
				}
				if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
				// cfdump var="#getData#"
				// Load the object
				if (arrayLen(getData) eq 0) {
					DbObj = EntityNew("PageType");
				} else {
					DbObj = EntityLoadByPk("PageType", getData[1]);
				}
				// cfdump var="#DbObj#"
				// Set the values.
				DbObj.setBlogRef(BlogDbObj);
				DbObj.setPageTypeName(pageTypeName);
				DbObj.setPageTypeDescription(pageTypeDescription);
				DbObj.setDate(now());
				// Save it
				EntitySave(DbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset pageTypeId = DbObj.getPageTypeId()>
	<cfif isDefined("debug") and debug>Page Type Table succesfully populated.<br/></cfif>
</cfif>	

<!--- ******************************************************************************************
Populate the Page table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'Page' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating Page</br/></cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM Page;
			DBCC CHECKIDENT ('[Page]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getPage.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<!--- Load the blog table and get the first record (there only should be one record at this time). This will pass back an object with the value of the blogId. This is needed as the setBlogRef is a foreign key and for some odd reason ColdFusion or Hybernate must have an object passed as a reference instead of a hardcoded value. --->
	<cfset BlogDbObj = entityLoadByPk("Blog", 1)>

	<cfoutput query="Data">

		<!--- Save the records into the table. --->
		<cfscript>
			transaction {
				PageTypeDbObj = entityLoadByPk("PageType", pageTypeRef);
				cfquery(name="getData", dbtype="hql") {
					writeOutput(" SELECT PageId FROM Page
						WHERE PageName = ");
					cfqueryparam(value=pageName, cfsqltype="varchar");
				}
				if (application.oracleEmptyText ?: false) { getData = application.emptyTextObj.fix(getData); }
				// cfdump var="#getData#"
				// Load the object
				if (arrayLen(getData) eq 0) {
					DbObj = EntityNew("Page");
				} else {
					DbObj = EntityLoadByPk("Page", getData[1]);
				}
				// cfdump var="#DbObj#"
				// Set the values.
				DbObj.setBlogRef(BlogDbObj);
				DbObj.setPageTypeRef(PageTypeDbObj);
				DbObj.setPageName(pageName);
				DbObj.setPageDescription(pageDescription);
				DbObj.setPagePath(pagePath);
				DbObj.setPageUrl(pageUrl);
				DbObj.setActive(active);
				DbObj.setDate(now());
				// Save it
				EntitySave(DbObj);
			}
		</cfscript>

	</cfoutput>

	<cfset pageId = DbObj.getPageId()>
	<cfif isDefined("debug") and debug>Page table succesfully populated.<br/></cfif>
</cfif>	

<!--- ******************************************************************************************
Populate the Page Content Template table.
********************************************************************************************--->
<cfif tablesToPopulate eq 'PageContentTemplate' or tablesToPopulate eq 'version3_85' or tablesToPopulate eq 'all'>	
	<cfif debug>Populating PageContentTemplate table</br/></cfif>
	<cfscript>
		if (resetTables) {
			reset = queryExecute("DELETE FROM PageContentTemplate;
			DBCC CHECKIDENT ('[PageContentTemplate]', RESEED, 0);", {});
		}
		// Get the data stored in the ini file.
		fileName = "getPageContentTemplate.txt";
		cffile(action="read", file="#dir##fileName#", variable="QueryObj");
	</cfscript>

	<!--- Convert the wddx to a ColdFusion query object --->
	<cfwddx action = "wddx2cfml" input = #QueryObj# output = "Data">
	<!---<cfdump var="#Data#">--->

	<!--- These link rows are written with plain SQL (2026-10-12). Written through ORM, only the first of the 96 rows reached the database when this section ran as part of a whole install - the rest were silently lost (but all 96 were written when this section ran on its own, so it depends on what the earlier sections leave in the Hibernate session; ormFlush() did not help). With 1 link, the site found no saved content templates (the Composite Footer, a custom menu, the pods): saving the Composite Footer appeared to work but the default footer always showed. The table is three plain columns, so SQL is simpler and certain. --->
	<cfoutput query="Data">
		<cfscript>
			if (isNumeric(pageRef) and isNumeric(contentTemplateRef)) {
				getPageContentTemplate = queryExecute("SELECT PageContentTemplateId FROM PageContentTemplate
				WHERE PageRef = :val
				AND ContentTemplateRef = :val2", {
					val = { value = val(pageRef), cfsqltype = "cf_sql_integer" },
					val2 = { value = val(contentTemplateRef), cfsqltype = "cf_sql_integer" }
				}, { datasource = application.dsn });
				if (not getPageContentTemplate.recordCount) {
					queryExecute("INSERT INTO PageContentTemplate (PageRef, ContentTemplateRef, #application.sqlDate#)
					VALUES (
						:val,
						:val2,
						:now
					)", {
						val = { value = val(pageRef), cfsqltype = "cf_sql_integer" },
						val2 = { value = val(contentTemplateRef), cfsqltype = "cf_sql_integer" },
						now = { value = now(), cfsqltype = "cf_sql_timestamp" }
					}, { datasource = application.dsn });
				}
			}
		</cfscript>
	</cfoutput>
	<cfif isDefined("debug") and debug>Page Content Template table succesfully populated.<br/></cfif>
</cfif>	
<cfif isDefined("debug") and debug>Completed installation.<br/></cfif>

<!--- Mark the blog as installed in the ini file--->
<cfscript>
	setProfileString(application.blogIniPath, "default", "installed", true);
	// The installer's profile step keeps the password and security answers in galaxie.ini.cfm in plain text so that this template can read them. The administrator has been saved with a hashed password and the blog is marked as installed, so don't leave them in the file (2026-10-12).
	cfloop(list="password,securityAnswer1,securityAnswer2,securityAnswer3", index="iniKey") {
		setProfileString(application.blogIniPath, "default", iniKey, "");
	}
	// Note: this is a copy of the blog.cfc's generateRandomString()
	public string function generateRandomPhrase(numeric numCharacters="8") output="false" {
		var chars = "abcdefghijklmnopqrstuvwxyz1234567890";
		var random = createObject("java", "java.util.Random").init();
		var result = createObject("java", "java.lang.StringBuffer").init(javaCast("int", arguments.numCharacters));
		var index = 0;
		for (index = "1"; index <= arguments.numCharacters; index++) {
			result.append(chars.charAt(random.nextInt(chars.length())));
		}
		return result.toString();
	}

</cfscript>
<!---</cfsilent>--->
