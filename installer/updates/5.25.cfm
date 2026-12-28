<!--- description: Outgoing webhooks (the Webhook and WebhookDelivery tables), and the new folder layout: Galaxie's own components are in models/ and api/, the settings file is in config/, and the pictures, scripts, styles and fonts that the browser loads are in assets/ (they were in common/). Files you added to the old folders, such as a licensed Kendo or fonts you uploaded, are moved to assets/, the old addresses saved in your posts and settings are changed to the new ones, and the old copies are removed. --->
<!--- 0. The tables for outgoing webhooks (2026-11-22, Integrations window). ORM normally makes them when the blog restarts after the upload. --->
<cfscript>
	ensureOrmTables("Webhook,WebhookDelivery,ApiToken,ApiChange,Plugin,PluginSetting");
	// 0b. The home page settings 4.8 added, empty on a blog from before 4.8 until Configure Homepage is used (2026-12-02): the latest posts, as on a new blog.
	cfloop(list="HomepageShowPages,HomepageShowCollections,HomepageShowBlogPosts", item="homepageColumn") {
		ormExecuteQuery("UPDATE BlogOption SET #homepageColumn# = :homepageDefault WHERE #homepageColumn# IS NULL", { homepageDefault: javacast("boolean", homepageColumn eq "HomepageShowBlogPosts") });
	}
	cfloop(list="HomepagePageIdList,HomepageCollectionIdList", item="homepageColumn") {
		ormExecuteQuery("UPDATE BlogOption SET #homepageColumn# = :blank WHERE #homepageColumn# IS NULL", { blank: "" });
	}
	// 1. Files the blog added to the old static folders go to assets/ first, so removing the old folders can't lose them.
	cfloop(list="js,css,fonts,images,libs", item="folderName") {
		moveLeftoverFiles("common/#folderName#", "assets/#folderName#");
	}
	moveLeftoverFiles("common/data", "tools/data");
	// 2. The old addresses saved in the database. Only these folders moved; /images/ and /enclosures/ keep their addresses.
	replaceSavedText(
	[ "Post.Body", "Post.MoreBody", "Post.PostHeader", "Post.CSS", "Post.JavaScript", "CarouselItem.CarouselItemBody",
	  "Container.ContainerContent", "ContentOutput.ContentOutputHtml", "ContentOutput.ContentOutputMobile", "CustomWindowContent.Content",
	  "ThemeSetting.CustomHeaderHtml", "ThemeSetting.FavIconHtml", "ThemeSetting.TailEndScripts", "BlogOption.KendoFolderPath", "BlogOption.JQueryCDNPath", "BlogOption.GoogleAnalyticsString",
	  "ThemeSetting.BlogBackgroundImage", "ThemeSetting.BlogBackgroundImageMobile", "ThemeSetting.HeaderBackgroundImage", "ThemeSetting.HeaderBodyDividerImage",
	  "ThemeSetting.MenuBackgroundImage", "ThemeSetting.LogoImage", "ThemeSetting.LogoImageMobile", "ThemeSetting.DefaultLogoImageForSocialMediaShare", "ThemeSetting.FooterImage",
	  "MenuLink.LinkUrl", "Map.CustomMarkerUrl",
	  "Users.Biography", "WebForm.ConfirmationMessage", "WebForm.Description", "Product.Description" ],
	[ { from: "/common/libs/", to: "/assets/libs/" }, { from: "/common/js/", to: "/assets/js/" }, { from: "/common/css/", to: "/assets/css/" },
	  { from: "/common/fonts/", to: "/assets/fonts/" }, { from: "/common/images/", to: "/assets/images/" },
	  { from: "/common/cfc/ProxyController.cfc", to: "/api/ProxyController.cfc" }, { from: "/common/services/", to: "/api/" } ]
);
	if (structKeyExists(application, "BlogOptionDbObj")) {
		application.kendoFolderPath = application.BlogOptionDbObj.getKendoFolderPath();
		// The jQuery address is a setting too: a blog that keeps jQuery on its own server has /common/libs/jquery/ there (found on galaxieblog.org, 2026-12-09).
		application.jQueryCDNPath = application.BlogOptionDbObj.getJQueryCDNPath();
	}
	application.blog.flushGalaxieCache(type = "all");
	// 3. The old copies. common/cfc/Application.cfc stays (it keeps anything left there from being requested), and so do
	// common/cfc/DatabaseOrmTypes.cfc (a 5.2 blog on the same Lucee server can look for it here while it starts, 2026-12-28),
	// common/services (its pages forward to api/ for addresses saved outside the blog) and org/camden/blog/blog.ini.cfm with
	// the Application.cfm next to it (an older version's settings; removeFiles never removes them).
	removeFiles([
	"common/cfc/AdminHome.cfc",
	"common/cfc/AdminNotes.cfc",
	"common/cfc/BlogPackage.cfc",
	"common/cfc/Bookings.cfc",
	"common/cfc/CommentReactions.cfc",
	"common/cfc/DatabaseUpdater.cfc",
	"common/cfc/DateTime.cfc",
	"common/cfc/DefaultContent.cfc",
	"common/cfc/EmailLog.cfc",
	"common/cfc/ErrorDigest.cfc",
	"common/cfc/Events.cfc",
	"common/cfc/ExcelExport.cfc",
	"common/cfc/Hero.cfc",
	"common/cfc/HtmlMinifier.cfc",
	"common/cfc/HtmlUtils.cfc",
	"common/cfc/Image.cfc",
	"common/cfc/IndexNow.cfc",
	"common/cfc/JSoup.cfc",
	"common/cfc/Locations.cfc",
	"common/cfc/MemberGroups.cfc",
	"common/cfc/MemberSignIn.cfc",
	"common/cfc/Members.cfc",
	"common/cfc/Moment.cfc",
	"common/cfc/NotificationLog.cfc",
	"common/cfc/NotificationSettings.cfc",
	"common/cfc/Passkeys.cfc",
	"common/cfc/Payments.cfc",
	"common/cfc/People.cfc",
	"common/cfc/PostAutosave.cfc",
	"common/cfc/PostRevisions.cfc",
	"common/cfc/Privacy.cfc",
	"common/cfc/ProxyController.cfc",
	"common/cfc/Pulse.cfc",
	"common/cfc/ReactionsProxy.cfc",
	"common/cfc/Renderer.cfc",
	"common/cfc/Scenes.cfc",
	"common/cfc/Setup.cfc",
	"common/cfc/Shop.cfc",
	"common/cfc/SignIn.cfc",
	"common/cfc/StringUtils.cfc",
	"common/cfc/TestUtility.cfc",
	"common/cfc/ThemeEditor.cfc",
	"common/cfc/TimeZone.cfc",
	"common/cfc/TwoStep.cfc",
	"common/cfc/Udf.cfc",
	"common/cfc/WebForms.cfc",
	"common/cfc/WindowsSignIn.cfc",
	"common/cfc/cfJson.cfc",
	"common/cfc/db",
	"common/cfc/importers",
	"common/cfc/services",
	"common/cfc/Galaxie.cfc",
	"common/cfc/Utils.cfc",
	"common/js", "common/css", "common/fonts", "common/images", "common/libs",
	"common/data", "common/db", "common/function", "common/java", "common/utilities", "common/codeWriter",
	"org/camden/blog/blog.cfc", "org/camden/blog/utils.cfc", "org/camden/blog/getPostFromWhere.cfm", "org/camden/blog/getPostOrderBy.cfm",
	"org/captcha", "org/gregoryalexander", "xmlrpc", "tags"
]);
</cfscript>
