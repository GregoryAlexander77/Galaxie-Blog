<!--- Run this template when releasing a new blog version when the database has changed (or when new stuff, like settings, or fonts, etc, have been added). This is used to dump the core db values into text files when someone is first installing GalaxieBlog --->

<!--- Common destination --->
<cfscript>
	destination = expandPath("#application.baseUrl#/tools/data/files");
	// Set the dsn
	dsn = "GalaxieDb";
	tables = "all";
</cfscript>

<!---****************************************************************************************
Blog table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'Blog')>
	
	<cfscript>
		dataFileName = "getBlog";
		Data = queryExecute("SELECT TOP (1) 
		  BlogId
		  ,1 as BlogTypeRef
		  ,'your-new-blog' as BlogName
		  ,'Your new blog' as BlogTitle
		  ,'http://www.myblog.com/index.cfm' as BlogUrl
		  ,'Your blog description' as BlogDescription
		  ,'' as BlogParentSiteName
		  ,'' as BlogParentSiteUrl
		  ,'' as BlogMetaKeywords
		  ,BlogLocale
		  ,'' as BlogDsn
		  ,'' as BlogDatabaseType
		  ,'' as BlogDsnUserName
		  ,'' as BlogDsnPassword
		  ,'' as BlogMailServer
		  ,'' as BlogMailServerUserName
		  ,'' as BlogMailServerPassword
		  ,'myblog@yournewblog.com' as BlogEmail
		  ,'myblog@yournewblog.com' as BlogEmailFailToAddress
		  ,'' as CcEmailAddress
		  ,'' BlogTimeZone
		  ,'' BlogServerTimeZone
		  ,0 as BlogServerTimeZoneOffset
		  ,'' IpBlockList
		  ,SaltAlgorithm
		  ,SaltAlgorithmSize
		  ,HashAlgorithm
		  ,ServiceKeyEncryptionPhrase
		  ,'4.5' as BlogVersion
		  ,'Bella''s Edition' as BlogVersionName
		  ,'' as BlogVersionDate
		  ,1 as IsProd
		  ,0 as BlogInstalled
		  ,'' as BlogInstallDate
		FROM Blog", {}, { datasource = dsn });
		blogId = Data.BlogId;
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>
	
<!---****************************************************************************************
Blog Option table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'BlogOption')>	

	<cfscript>
		dataFileName = "getBlogOption";
		// BlogTypeRef is a new column in 3.57
		Data = queryExecute("SELECT 
		  1 as BlogRef
		  ,1 as BlogTypeRef
		  ,'https://ajax.googleapis.com/ajax/libs/jquery/3.7.1/jquery.min.js' as JQueryCDNPath
		  ,'/assets/libs/kendoCore/' as KendoFolderPath
		  ,0 as KendoCommercial
		  ,0 as UseSsl
		  ,0 as ServerRewriteRuleInPlace
		  ,1 as DeferScriptsAndCss
		  ,1 as MinimizeCode
		  ,0 as DisableCache
		  ,1 as SendDiagnostics
		  ,1 as LogVisitors
		  ,12 as MonthsToRetainVisitorLog
		  ,6 as MonthsToRetainAdminLog
		  ,12 as EntriesPerBlogPage
		  ,1 as BlogModerated
		  ,1 as UseCaptcha
		  ,1 as AllowGravatar
		  ,0 as IncludeGsap
		  ,0 as IncludeDisqus
		  ,'Plyr' as DefaultMediaPlayer
		  ,'LowRes' as BackgroundImageResolution
		  ,'' as AddThisApiKey
		  ,'' as AddThisToolboxString
		  ,'' as DisqusBlogIdentifier
		  ,'' as DisqusApiKey
		  ,'' as DisqusApiSecret
		  ,'' as DisqusAuthTokenKey
		  ,'' as DisqusAuthUrl
		  ,'' as DisqusAuthTokenUrl
		  ,'' as BingMapsApiKey
		  ,'' as AzureMapsApiKey
		  ,'' as FacebookAppId
		  ,'' as TwitterAppId
		  ,'' as GoogleAnalyticsString
		FROM BlogOption", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>
		
<!---****************************************************************************************
Blog Option table (new in 3.57)
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'BlogType')>	

	<cfscript>
		dataFileName = "getBlogType";
		Data = queryExecute("SELECT 
			BlogTypeId,
      		BlogType,
      		Active,
      		Date
  		FROM BlogType", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">

</cfif>	
		
<!---****************************************************************************************
Capability table
*****************************************************************************************--->		
<cfif tables eq 'all' or listFindNoCase(tables, 'Capability')>	
	
	<cfscript>
		dataFileName = "getCapability";
		Data = queryExecute("SELECT
		CapabilityId
		,1 as BlogRef
		,'' as RoleRef
		,CapabilityUuid
		,CapabilityName
		,CapabilityUiLabel
		,CapabilityDescription
		FROM Capability
		ORDER BY CapabilityName", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">

</cfif>	
<!---****************************************************************************************
Font table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'Font')>		
	<cfscript>
		dataFileName = "getFont";
		Data = queryExecute("SELECT
		  Font
		  ,FontAlias
		  ,FontWeight
		  ,Italic
		  ,FontType
		  ,FileName
		  ,WebSafeFont
		  ,WebSafeFallback
		  ,GoogleFont
		  ,SelfHosted
		  ,Woff
		  ,Woff2
		  ,UseFont
		FROM Font
		WHERE Font <> ''
		ORDER BY Font", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
		
</cfif>
		
<!---****************************************************************************************
Kendo Theme Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'KendoTheme')>
	
	<cfscript>
		dataFileName = "getKendoTheme";
		Data = queryExecute("SELECT
		  KendoTheme
		  ,KendoCommonCssFileLocation
		  ,KendoThemeCssFileLocation
		  ,KendoThemeMobileCssFileLocation
		  ,DarkTheme
		FROM KendoTheme
		ORDER BY KendoTheme", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>
		
<!---****************************************************************************************
Map Provider Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'MapProvider')>
	
	<cfscript>
		dataFileName = "getMapProvider";
		Data = queryExecute("SELECT 
		  MapProvider
		FROM MapProvider
		ORDER BY MapProvider", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
</cfif>
		
<!---****************************************************************************************
Map Type Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'MapType')>	
	
	<cfscript>
		dataFileName = "getMapType";
		Data = queryExecute("SELECT        
		dbo.MapType.MapType, 
		dbo.MapType.MapProviderRef, 
		dbo.MapProvider.MapProvider
		FROM dbo.MapType INNER JOIN
		dbo.MapProvider ON dbo.MapType.MapProviderRef = dbo.MapProvider.MapProviderId
		ORDER BY MapType", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>
<!---****************************************************************************************
Media Type Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'MediaType')>
	
	<cfscript>
		dataFileName = "getMediaType";
		Data = queryExecute("SELECT
		  MediaTypeStrId
		  ,MediaType
		  ,Description
		FROM MediaType
		ORDER BY MediaType", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
		
</cfif>	
<!---****************************************************************************************
Mime Type Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'MimeType')>
	<cfscript>
		dataFileName = "getMimeType";
		Data = queryExecute("SELECT 
		  MimeType
		  ,Extension
		  ,Description
		FROM MimeType
		ORDER BY MimeType", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
</cfif>
<!---****************************************************************************************
Role Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'Role')>	

	<cfscript>
		dataFileName = "getRole";
		Data = queryExecute("SELECT
		  #BlogId# as BlogRef
		  ,RoleUuid
		  ,RoleName
		  ,Description
		FROM Role
		ORDER BY RoleName", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
</cfif>	
<!---****************************************************************************************
Role Capability Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'RoleCapability')>	
	
	<cfscript>
		dataFileName = "getRoleCapability";
		Data = queryExecute("SELECT        
		dbo.RoleCapability.BlogRef, 
		dbo.RoleCapability.RoleRef, 
		dbo.Role.RoleName, 
		dbo.RoleCapability.CapabilityRef, 
		dbo.Capability.CapabilityName
		FROM dbo.Role INNER JOIN
		dbo.RoleCapability ON dbo.Role.RoleId = dbo.RoleCapability.RoleRef INNER JOIN
		dbo.Capability ON dbo.RoleCapability.CapabilityRef = dbo.Capability.CapabilityId", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
		
</cfif>	
<!---****************************************************************************************
Theme Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'Theme')>	
	
	<cfscript>
		dataFileName = "getTheme";
		Data = queryExecute("SELECT        
		dbo.Theme.BlogRef, 
		dbo.Theme.KendoThemeRef, 
		dbo.KendoTheme.KendoTheme, 
		dbo.Theme.ThemeSettingRef, 
		dbo.Theme.ThemeAlias, 
		ThemeName,
		dbo.Theme.ThemeGenre, 
		dbo.Theme.SelectedTheme, 
		dbo.Theme.UseTheme, 
		dbo.Theme.DarkTheme
		FROM dbo.Theme INNER JOIN
		dbo.KendoTheme ON dbo.Theme.KendoThemeRef = dbo.KendoTheme.KendoThemeId
		ORDER BY ThemeName", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">

</cfif>
<!---****************************************************************************************
Theme Setting Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'ThemeSetting')>	
	
	<cfscript>
		dataFileName = "getThemeSetting";
		Data = queryExecute("SELECT      
		dbo.Theme.ThemeId,
		dbo.Theme.ThemeName,
		dbo.ThemeSetting.FontRef, 
		dbo.Font.Font as BodyFont, 
		dbo.ThemeSetting.FontSize, 
		dbo.ThemeSetting.FontSizeMobile, 
		dbo.ThemeSetting.Breakpoint, 
		dbo.ThemeSetting.ContentWidth, 
		dbo.ThemeSetting.MainContainerWidth, 
		dbo.ThemeSetting.SideBarContainerWidth, 
		dbo.ThemeSetting.SiteOpacity, 
		dbo.ThemeSetting.CustomHeaderHtml,
		dbo.ThemeSetting.CustomHeaderHtmlApplyAcrossThemes,
		dbo.ThemeSetting.FavIconHtml, 
		dbo.ThemeSetting.FavIconHtmlApplyAcrossThemes, 
		dbo.ThemeSetting.IncludeBackgroundImages, 
		dbo.ThemeSetting.BlogBackgroundImage, 
		dbo.ThemeSetting.BlogBackgroundImageMobile, 
		dbo.ThemeSetting.BlogBackgroundImageRepeat, 
		dbo.ThemeSetting.BlogBackgroundImagePosition, 
		dbo.ThemeSetting.BlogBackgroundColor, 
		dbo.ThemeSetting.StretchHeaderAcrossPage, 
		dbo.ThemeSetting.HeaderBackgroundColor, 
		dbo.ThemeSetting.HeaderBackgroundImage, 
		dbo.ThemeSetting.HeaderBodyDividerImage, 
		dbo.ThemeSetting.MenuFontRef, 
		MenuFont.Font AS MenuFont, 
		dbo.ThemeSetting.CoverKendoMenuWithMenuBackgroundImage, 
		dbo.ThemeSetting.LogoImageMobile, 
		dbo.ThemeSetting.LogoMobileWidth, 
		dbo.ThemeSetting.LogoImage, 
		dbo.ThemeSetting.LogoPaddingTop, 
		dbo.ThemeSetting.LogoPaddingRight, 
		dbo.ThemeSetting.LogoPaddingLeft, 
		dbo.ThemeSetting.LogoPaddingBottom, 
		dbo.ThemeSetting.DefaultLogoImageForSocialMediaShare, 
		dbo.ThemeSetting.BlogNameTextColor, 
		dbo.ThemeSetting.BlogNameFontRef, 
		BlogNameFont.Font AS BlogNameFont, 
		dbo.ThemeSetting.BlogNameFontSize, 
		dbo.ThemeSetting.BlogNameFontSizeMobile, 
		dbo.ThemeSetting.DisplayBlogName,
		dbo.ThemeSetting.MenuBackgroundImage, 
		dbo.ThemeSetting.AlignBlogMenuWithBlogContent, 
		dbo.ThemeSetting.TopMenuAlign, 
		dbo.ThemeSetting.FooterImage, 
		dbo.ThemeSetting.TailEndScripts, 
		dbo.ThemeSetting.TailEndScriptsApplyAcrossThemes,
		dbo.ThemeSetting.WebPImagesIncluded
		FROM            dbo.ThemeSetting INNER JOIN
		dbo.Theme ON dbo.ThemeSetting.ThemeSettingId = dbo.Theme.ThemeSettingRef INNER JOIN
		dbo.Font ON dbo.ThemeSetting.FontRef = dbo.Font.FontId INNER JOIN
		dbo.Font AS BlogNameFont ON dbo.ThemeSetting.BlogNameFontRef = BlogNameFont.FontId INNER JOIN
		dbo.Font AS MenuFont ON dbo.ThemeSetting.MenuFontRef = MenuFont.FontId", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
		
</cfif>	
<!---****************************************************************************************
User Role Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'UserRole')>	
	
	<cfscript>
		dataFileName = "getUserRole";
		Data = queryExecute("SELECT   
			#BlogId# as BlogRef,
			dbo.UserRole.UserRoleId, 
			dbo.UserRole.UserRef, 
			dbo.Users.FullName, 
			dbo.UserRole.RoleRef, 
			dbo.Role.RoleName, 
			dbo.UserRole.Date
		FROM dbo.UserRole INNER JOIN
		dbo.Users ON dbo.UserRole.UserRef = dbo.Users.UserId INNER JOIN
		dbo.Role ON dbo.UserRole.RoleRef = dbo.Role.RoleId", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
		
</cfif>	
<!---****************************************************************************************
Users Table
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'Users')>
	
	<cfscript>
		dataFileName = "getUsers";
		Data = queryExecute("SELECT 
		  #BlogId# as BlogRef
		  ,'' as MediaRef
		  ,'MyFirstName' as FirstName
		  ,'MyLastName' as LastName
		  ,'MyFirstName MyLastName' as FullName
		  ,'' as DisplayName
		  ,'' as Email
		  ,'' as Website
		  ,'' as Biography
		  ,Status
		  ,'Admin' as UserName
		  ,'' as Password
		  ,'' as Salt
		  ,'MyPassword' as TemporaryPassword
		  ,1 as ChangePasswordOnLogin
		  ,'' as LastLogin
		  ,1 as Active
		  ,'' as SecurityAnswer1
		  ,'' as SecurityAnswer2
		  ,'' as SecurityAnswer3
		  ,'' as SecurityRandomQuestion
		  ,'' as SecurityRandomAnswer
		FROM Users
		ORDER BY User", {}, { datasource = dsn });
	</cfscript>

	<!---<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>--->
	<!---Convert it to a cf query --->
	<!---<cfset blogQry = EntityToQuery( BlogDbObj )>--->
	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>

<!---****************************************************************************************
Content Template Type
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'ContentTemplateType')>
	
	<cfscript>
		dataFileName = "getContentTemplateType";
		Data = queryExecute("SELECT TOP (1000) ContentTemplateTypeId
			,ContentTemplateType
			,ContentTemplateTypeDesc
			,Date
		FROM ContentTemplateType
		ORDER BY ContentTemplateTypeId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>
		
<!---****************************************************************************************
Content Template
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'ContentTemplate')>
	
	<cfscript>
		dataFileName = "getContentTemplate";
		Data = queryExecute("SELECT ContentTemplateId
			,ContentTemplateTypeRef
			,ParentTemplatePath
			,ContentTemplateName
			,ContentTemplateDesc
			,ContentTemplatePath
			,ContentTemplateUrl
			,CustomOutput
			,LastCached
			,Active
			,Date
		FROM ContentTemplate
		ORDER BY ContentTemplateId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>

<!---****************************************************************************************
Content Zone
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'ContentZone')>
	
	<cfscript>
		dataFileName = "getContentZone";
		Data = queryExecute("SELECT ContentZoneId
			,BlogRef
			,PageRef
			,ContentZoneName
			,ContentZoneDesc
			,DefaultZone
			,Date
		FROM ContentZone
		ORDER BY ContentZoneId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>

<!---****************************************************************************************
Content Template Zone
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'ContentTemplateContentZone')>
	
	<cfscript>
		dataFileName = "getContentTemplateContentZone";
		Data = queryExecute("SELECT ContentTemplateContentZoneId
			,Date
			,ContentTemplateRef
			,ContentZoneRef
		FROM ContentTemplateContentZone
		ORDER BY ContentTemplateContentZoneId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>

<!---****************************************************************************************
Page Type
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'PageType')>
	
	<cfscript>
		dataFileName = "getPageType";
		Data = queryExecute("SELECT PageTypeId
			,BlogRef
			,PageTypeName
			,PageTypeDescription
			,Date
		FROM PageType
		ORDER BY PageTypeId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>

<!---****************************************************************************************
Page
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'Page')>
	
	<cfscript>
		dataFileName = "getPage";
		Data = queryExecute("SELECT PageId
			,BlogRef
			,PageTypeRef
			,PageName
			,PageDescription
			,PagePath
			,PageUrl
			,Active
			,Date
		FROM Page
		ORDER BY PageId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
	
</cfif>

<!---****************************************************************************************
PageContentTemplate
*****************************************************************************************--->
<cfif tables eq 'all' or listFindNoCase(tables, 'PageContentTemplate')>
	
	<cfscript>
		dataFileName = "getPageContentTemplate";
		Data = queryExecute("SELECT PageContentTemplateId
			,PageRef
			,ContentTemplateRef
			,Date
		FROM PageContentTemplate
		ORDER BY PageContentTemplateId", {}, { datasource = dsn });
	</cfscript>

	<cfdump var="#Data#">

	<cfwddx
		action="cfml2wddx"
		input="#Data#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataFileName#.txt" output="#blogDataXml#">
		
	This is written
	
</cfif>