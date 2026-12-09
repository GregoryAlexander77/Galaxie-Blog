<!--- description: Fills in default values for the columns added since 4.7 (Page Collection Show in Menu and the two top menu names, Post hero overlay font size, cover image, animation effect and options; BlogOption image quality, no-image fallback mode, carousel count, animation defaults). ORM adds the columns themselves on restart (dbcreate="update"); this only fills rows that were created before those columns existed, so existing posts and blog options don't read as NULL. Safe to run more than once. --->
<cfscript>
	cfquery(name="backfillPostHeroText", dbtype="hql") {
		writeOutput(" UPDATE Post SET HeroOverlayFontSize = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE HeroOverlayFontSize IS NULL ");
	}
	cfquery(name="backfillPostHeroCover", dbtype="hql") {
		writeOutput(" UPDATE Post SET HeroCoverImageUrl = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE HeroCoverImageUrl IS NULL ");
	}
	cfquery(name="backfillPostHeroAnimation", dbtype="hql") {
		writeOutput(" UPDATE Post SET HeroAnimationEffect = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE HeroAnimationEffect IS NULL ");
	}
	cfquery(name="backfillPostHeroAnimationOptions", dbtype="hql") {
		writeOutput(" UPDATE Post SET HeroAnimationOptions = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE HeroAnimationOptions IS NULL ");
	}
	cfquery(name="backfillBlogOptionImageQuality", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET DefaultImageQuality = ");
		cfqueryparam(value="0.8", cfsqltype="cf_sql_float");
		writeOutput(" WHERE DefaultImageQuality IS NULL ");
	}
	cfquery(name="backfillBlogOptionFallbackMode", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET NoImageFallbackMode = ");
		cfqueryparam(value="generic", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE NoImageFallbackMode IS NULL ");
	}
	cfquery(name="backfillBlogOptionCarouselCount", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET HeroCarouselImageCount = ");
		cfqueryparam(value="1", cfsqltype="cf_sql_integer");
		writeOutput(" WHERE HeroCarouselImageCount IS NULL ");
	}
	cfquery(name="backfillBlogOptionAnimationEffect", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET AnimationEffect = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE AnimationEffect IS NULL ");
	}
	cfquery(name="backfillBlogOptionAnimationOptions", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET AnimationOptions = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE AnimationOptions IS NULL ");
	}
	// 2026-10-10: the 4.8 top menu (Configure Menu). Fill the new columns' blanks, carry the old single "parent site" link
	// from Blog Settings over as the first Menu link, and keep a menu of "docs-" collections (which the old menu listed
	// automatically under "Docs") showing under the same name. Each step only fills in what is missing.
	cfquery(name="backfillPageCollectionShowInMenu", dbtype="hql") {
		writeOutput(" UPDATE PageCollection SET ShowInMenu = ");
		cfqueryparam(value="false", cfsqltype="cf_sql_bit");
		writeOutput(" WHERE ShowInMenu IS NULL ");
	}
	cfquery(name="backfillBlogOptionCollectionsMenuLabel", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET CollectionsMenuLabel = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE CollectionsMenuLabel IS NULL ");
	}
	cfquery(name="backfillBlogOptionMobileMenuLabel", dbtype="hql") {
		writeOutput(" UPDATE BlogOption SET MobileMenuLabel = ");
		cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		writeOutput(" WHERE MobileMenuLabel IS NULL ");
	}
	menuMigrationBlog = entityLoadByPK("Blog", 1);
	if (isObject(menuMigrationBlog)
		and arrayLen(ormExecuteQuery("FROM MenuLink WHERE BlogRef = :blogId", { blogId = menuMigrationBlog.getBlogId() })) eq 0
		and not isNull(menuMigrationBlog.getBlogParentSiteName()) and len(trim(menuMigrationBlog.getBlogParentSiteName()))
		and not isNull(menuMigrationBlog.getBlogParentSiteUrl()) and len(trim(menuMigrationBlog.getBlogParentSiteUrl()))) {
		menuMigrationLink = entityNew("MenuLink");
		menuMigrationLink.setBlogRef(menuMigrationBlog.getBlogId());
		menuMigrationLink.setLabel(trim(menuMigrationBlog.getBlogParentSiteName()));
		menuMigrationLink.setLinkUrl(trim(menuMigrationBlog.getBlogParentSiteUrl()));
		menuMigrationLink.setNewWindow(false);
		menuMigrationLink.setSortOrder(1);
		menuMigrationLink.setDate(now());
		entitySave(menuMigrationLink);
	}
	menuMigrationDocsCollections = ormExecuteQuery("FROM PageCollection WHERE CollectionAlias LIKE 'docs-%'");
	if (arrayLen(menuMigrationDocsCollections)) {
		for (menuMigrationCollection in menuMigrationDocsCollections) {
			if (isNull(menuMigrationCollection.getShowInMenu()) or not menuMigrationCollection.getShowInMenu()) {
				menuMigrationCollection.setShowInMenu(true);
				entitySave(menuMigrationCollection);
			}
		}
		cfquery(name="nameDocsMenu", dbtype="hql") {
			writeOutput(" UPDATE BlogOption SET CollectionsMenuLabel = ");
			cfqueryparam(value="Docs", cfsqltype="cf_sql_varchar");
			writeOutput(" WHERE CollectionsMenuLabel IS NULL OR CollectionsMenuLabel = ");
			cfqueryparam(value="", cfsqltype="cf_sql_varchar");
		}
	}
</cfscript>
