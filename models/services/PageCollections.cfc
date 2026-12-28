component displayName="PageCollections" output="true" hint="Page collections, the menu and the homepage settings. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.pageCollections." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //******************************************************************************************************************
	// 			Page Collections - a themed index linking out to two or more Pages (e.g. a Portfolio). Membership is
	// 			decided from the Page side (see PageCollectionMemberLookup, managed via raw SQL rather than an ORM
	// 			many-to-many - Post's own Categories/Tags many-to-many properties are inverse=true on both sides and
	// 			silently do not persist through entity setters in this codebase). See [[front-page-page-groups-design-rethink]].
	// //********************************************************************************************************************

	public numeric function savePageCollection(numeric pageCollectionId="0", required string title, string description="", string heroImageUrl hint="Omit to keep the current value - hero images are saved by savePageCollectionHeroImage, so callers that only edit other fields must not overwrite it.", string externalUrl="" hint="When set, this Collection is a pure cross-link - see PageCollection.cfc's own comment on ExternalUrl.", string menuOrder="" hint="Position in the top menu's collections menu. Blank keeps the current value.", string showInMenu="" hint="2026-10-10: true/false - list this collection in the top menu's collections menu. Blank keeps the current value.") output="false" hint="Creates a new Page Collection (pageCollectionId=0) or updates an existing one's basic fields." {
		var pc = "";
		transaction {
			if (arguments.pageCollectionId eq 0) {
				pc = entityNew("PageCollection");
				// The blog's row loaded in this request (2026-12-28): BoxLang can't save with the one that the application keeps.
				pc.setBlogRef(entityLoadByPK("Blog", application.BlogDbObj.getBlogId()));
				// Never an alias a page or another collection already has (2026-12-08, see makeUniqueAlias).
				pc.setCollectionAlias(variables.blog.makeUniqueAlias(variables.blog.makeAddress(arguments.title), "collection"));
				pc.setThemeRef(0);
				pc.setCreated(now());
				// Never NULL: getAllPageCollections reads it, and on Lucee a NULL leaves the key out of its row (2026-12-08).
				pc.setHeroImageUrl("");
			} else {
				pc = entityLoadByPK("PageCollection", arguments.pageCollectionId);
			}
			pc.setTitle(arguments.title);
			pc.setDescription(arguments.description);
			if (isDefined("arguments.heroImageUrl")) {
				pc.setHeroImageUrl(arguments.heroImageUrl);
			}
			pc.setExternalUrl(arguments.externalUrl);
			if (len(arguments.menuOrder)) {
				pc.setMenuOrder(val(arguments.menuOrder));
			}
			if (isBoolean(arguments.showInMenu)) {
				pc.setShowInMenu(arguments.showInMenu ? true : false);
			}
			EntitySave(pc);
		}
		// A title without letters or digits of ours (Chinese, Russian): collection-<id>, now that it has an id.
		if (arguments.pageCollectionId eq 0 and not len(pc.getCollectionAlias() ?: "")) {
			transaction {
				pc.setCollectionAlias(variables.blog.makeUniqueAlias(variables.blog.makeAddress(arguments.title, "collection", pc.getPageCollectionId()), "collection", pc.getPageCollectionId()));
				EntitySave(pc);
			}
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return pc.getPageCollectionId();
	}

	// //************************************************************************************************
	// 		Top menu (2026-10-10, 4.8): the owner's own links in the Menu dropdown, the collections menu and its
	// 		label, and the label of the single dropdown that combines Categories and Collections on phones. Used by
	// 		includes/templates/content/header/navigationMenu.cfm and the admin site's Configure Menu window.
	// //**************************************************************************************************

	public array function getMenuLinks() output="false" hint="The blog owner's own Menu links, in order: an array of {menuLinkId, label, linkUrl, newWindow}." {
		var links = [];
		var rows = ormExecuteQuery("FROM MenuLink WHERE BlogRef = :blogId ORDER BY SortOrder ASC, MenuLinkId ASC", { blogId = application.BlogDbObj.getBlogId() });
		var row = "";
		for (row in rows) {
			arrayAppend(links, {
				menuLinkId: row.getMenuLinkId(),
				label: isNull(row.getLabel()) ? "" : row.getLabel(),
				linkUrl: isNull(row.getLinkUrl()) ? "" : row.getLinkUrl(),
				newWindow: (not isNull(row.getNewWindow()) and isBoolean(row.getNewWindow()) and row.getNewWindow())
			});
		}
		return links;
	}

	public struct function getMenuLabels() output="false" hint="The two top menu labels, with their defaults filled in: {collections ('Collections'), mobile ('Explore')}, and combined: true when Categories and the collections menu are one menu on computers too (Configure Menu, 2026-10-24)." {
		var labels = { collections: "Collections", mobile: "Explore", combined: false };
		// A blog setting (application.events, as the Site Wizard's footer choice), not a column, so no database change.
		if (structKeyExists(application, "events")) {
			labels.combined = application.events.getSetting(0, "menuCombined", "") eq "1";
		}
		// isNull() first: on a row from before these columns existed the getter returns null, and on Lucee assigning
		// null to a variable leaves it undefined.
		if (not isNull(application.BlogOptionDbObj.getCollectionsMenuLabel()) and len(trim(application.BlogOptionDbObj.getCollectionsMenuLabel()))) {
			labels.collections = trim(application.BlogOptionDbObj.getCollectionsMenuLabel());
		}
		if (not isNull(application.BlogOptionDbObj.getMobileMenuLabel()) and len(trim(application.BlogOptionDbObj.getMobileMenuLabel()))) {
			labels.mobile = trim(application.BlogOptionDbObj.getMobileMenuLabel());
		}
		return labels;
	}

	public array function getMenuCollections() output="false" hint="The Page Collections to list in the top menu: marked Show in Menu and live (enough member pages to have a working address), in Menu Order then title." {
		var menuCollections = [];
		var oneCollection = "";
		for (oneCollection in getAllPageCollections()) {
			if (oneCollection.showInMenu and oneCollection.visible) {
				arrayAppend(menuCollections, oneCollection);
			}
		}
		return menuCollections;
	}

	public boolean function isSafeMenuLinkUrl(required string linkUrl) output="false" hint="A Menu link may be a web address (http/https), an address on this site (starting with /), or an email link (mailto:). Anything else - javascript: in particular - is refused." {
		return reFindNoCase("^(https?://|/|mailto:)", trim(arguments.linkUrl)) eq 1;
	}

	public struct function saveMenuSettings(required array links hint="Array of structs: {label, linkUrl, newWindow}, in display order.", string collectionsMenuLabel="", string mobileMenuLabel="") output="false" hint="Saves the Configure Menu window: replaces the owner's Menu links (in the given order) and saves the two labels. Returns {success, errorMessage}." {
		var result = { success: false, errorMessage: "" };
		var oneLink = "";
		var newLink = "";
		var position = 0;
		var freshBlogOption = "";
		// Check everything before changing anything.
		for (oneLink in arguments.links) {
			if (not structKeyExists(oneLink, "label") or not len(trim(oneLink.label)) or not structKeyExists(oneLink, "linkUrl") or not len(trim(oneLink.linkUrl))) {
				result.errorMessage = "Every link needs both a label and an address.";
				return result;
			}
			if (not isSafeMenuLinkUrl(oneLink.linkUrl)) {
				result.errorMessage = "The address for """ & oneLink.label & """ must start with http://, https://, / or mailto:.";
				return result;
			}
		}
		transaction {
			ormExecuteQuery("DELETE FROM MenuLink WHERE BlogRef = :blogId", { blogId = application.BlogDbObj.getBlogId() });
			for (oneLink in arguments.links) {
				position = position + 1;
				newLink = entityNew("MenuLink");
				newLink.setBlogRef(application.BlogDbObj.getBlogId());
				newLink.setLabel(left(trim(oneLink.label), 125));
				newLink.setLinkUrl(left(trim(oneLink.linkUrl), 500));
				newLink.setNewWindow(structKeyExists(oneLink, "newWindow") and isBoolean(oneLink.newWindow) and oneLink.newWindow);
				newLink.setSortOrder(position);
				newLink.setDate(variables.blog.blogNow());
				EntitySave(newLink);
			}
			freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
			freshBlogOption.setCollectionsMenuLabel(left(trim(arguments.collectionsMenuLabel), 50));
			freshBlogOption.setMobileMenuLabel(left(trim(arguments.mobileMenuLabel), 50));
			EntitySave(freshBlogOption);
		}
		// Refresh the shared copy, same as saveHomepageSettings, then rebuild every cached menu.
		application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
		variables.blog.flushGalaxieCache('menu');
		result.success = true;
		return result;
	}

	public boolean function deletePageCollection(required numeric pageCollectionId) output="false" hint="Deletes a Page Collection and its membership links. Member pages themselves are not affected." {
		var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId);
		if (not isObject(pc)) {
			return false;
		}
		transaction {
			queryExecute("DELETE FROM PageCollectionMemberLookup
				WHERE PageCollectionRef = :pageCollectionId", { pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			EntityDelete(pc);
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return true;
	}

	public numeric function getPageCollectionMemberCount(required numeric pageCollectionId) output="false" hint="How many Pages currently belong to this Collection." {
		var Data = "";
		Data = queryExecute("SELECT COUNT(*) AS MemberCount
			FROM PageCollectionMemberLookup
			WHERE PageCollectionRef = :pageCollectionId", { pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		return val(Data.MemberCount);
	}

	public numeric function getPageCollectionRequiredMinimum(required numeric pageCollectionId) output="false" hint="How many member pages a Collection needs before it's visible/usable. Normally 2 (stops a Collection being used as a disguised single-page icon) - but only 1 for a cross-link Collection (ExternalUrl set), since that rationale doesn't apply to a deliberate external pointer." {
		var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId);
		if (isObject(pc) and len(pc.getExternalUrl())) {
			return 1;
		}
		return 2;
	}

	public boolean function isPageCollectionVisible(required numeric pageCollectionId) output="false" hint="A Collection only gets a working URL / is selectable in Configure Homepage once it has enough members - see getPageCollectionRequiredMinimum()." {
		return getPageCollectionMemberCount(arguments.pageCollectionId) gte getPageCollectionRequiredMinimum(arguments.pageCollectionId);
	}

	public array function getAllPageCollections() output="false" hint="Every Page Collection for this blog, with member count and visibility computed, alphabetical by Title." {
		var Data = [];
		var result = [];
		var i = 0;
		var oneMemberCount = 0;
		var oneRequiredMinimum = 2;
		var oneNeeded = 0;
		// 2026-10-10: try with the 4.8 ShowInMenu column first. If the database doesn't have it yet (the new code was
		// uploaded before the ORM restart that adds it), run the same query without it rather than failing - this function
		// feeds the top menu on every page, so a failure here took down the whole site on gregoryalexander.com.
		try {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					PageCollectionId as PageCollectionId,
					Title as Title,
					Description as Description,
					COALESCE(HeroImageUrl, '') as HeroImageUrl,
					COALESCE(HeroGradient, '') as HeroGradient,
					COALESCE(HeroOverlayText, '') as HeroOverlayText,
					COALESCE(HeroOverlayTextColor, '') as HeroOverlayTextColor,
					COALESCE(CollectionAlias, '') as CollectionAlias,
					ThemeRef as ThemeRef,
					ExternalUrl as ExternalUrl,
					COALESCE(MenuOrder, 0) as MenuOrder, ");
				writeOutput(" CASE WHEN ShowInMenu = true THEN 1 ELSE 0 END as ShowInMenu
					)
					FROM PageCollection as PageCollection
					WHERE PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					ORDER BY COALESCE(MenuOrder, 0) ASC, Title ASC ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		} catch (any cfcatch) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					PageCollectionId as PageCollectionId,
					Title as Title,
					Description as Description,
					COALESCE(HeroImageUrl, '') as HeroImageUrl,
					COALESCE(HeroGradient, '') as HeroGradient,
					COALESCE(HeroOverlayText, '') as HeroOverlayText,
					COALESCE(HeroOverlayTextColor, '') as HeroOverlayTextColor,
					COALESCE(CollectionAlias, '') as CollectionAlias,
					ThemeRef as ThemeRef,
					ExternalUrl as ExternalUrl,
					COALESCE(MenuOrder, 0) as MenuOrder
					)
					FROM PageCollection as PageCollection
					WHERE PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					ORDER BY COALESCE(MenuOrder, 0) ASC, Title ASC ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		cfloop(from="1", to=arrayLen(Data), index="i") {
			oneMemberCount = getPageCollectionMemberCount(Data[i]["PageCollectionId"]);
			oneRequiredMinimum = len(Data[i]["ExternalUrl"]) ? 1 : 2;
			oneNeeded = oneRequiredMinimum - oneMemberCount;
			// HeroGradient/HeroOverlayText/HeroOverlayTextColor are newly added columns - any pre-existing row
			// still has a true SQL NULL for them until explicitly saved once. On Lucee, a null scalar in a HQL
			// "SELECT new Map(...)" projection is left out of the resulting java.util.HashMap entirely (not present
			// with a null value). On Adobe ColdFusion, projecting a column that is NULL on every returned row throws
			// java.lang.NullPointerException: types[i] is null at query execution time (Hibernate can't infer a type
			// with no non-null sample) - the COALESCE(..., '') above avoids this on both engines, same as the
			// LEFT JOINed fields in getPageCollectionByPageCollectionId() above, just for a plain column instead of a join.
			arrayAppend(result, {
				pageCollectionId: Data[i]["PageCollectionId"],
				title: Data[i]["Title"],
				description: Data[i]["Description"],
				collectionAlias: Data[i]["CollectionAlias"],
				heroImageUrl: Data[i]["HeroImageUrl"],
				heroGradient: structKeyExists(Data[i], "HeroGradient") ? Data[i]["HeroGradient"] : "",
				heroOverlayText: structKeyExists(Data[i], "HeroOverlayText") ? Data[i]["HeroOverlayText"] : "",
				heroOverlayTextColor: structKeyExists(Data[i], "HeroOverlayTextColor") ? Data[i]["HeroOverlayTextColor"] : "",
				themeRef: Data[i]["ThemeRef"],
				externalUrl: Data[i]["ExternalUrl"],
				menuOrder: Data[i]["MenuOrder"],
				showInMenu: (structKeyExists(Data[i], "ShowInMenu") and Data[i]["ShowInMenu"] eq 1),
				memberCount: oneMemberCount,
				requiredMinimum: oneRequiredMinimum,
				visible: (oneMemberCount gte oneRequiredMinimum),
				status: (oneMemberCount gte oneRequiredMinimum) ? "Live" : "Needs " & oneNeeded & " more page" & (oneNeeded neq 1 ? "s" : "")
			});
		}
		return result;
	}

	public array function getEligiblePageCollectionsForHomepage() output="false" hint="Every visible (2+ member) Page Collection, alphabetical - the set selectable in Configure Homepage, and shown on /collections and the Page Collections pod." {
		var all = getAllPageCollections();
		var result = [];
		var one = "";
		for (one in all) {
			if (one.visible) {
				arrayAppend(result, one);
			}
		}
		return result;
	}

	public array function getPageCollectionsForPost(required numeric postId) output="false" hint="Every Page Collection a given Post/Page currently belongs to." {
		var Data = "";
		var result = [];
		Data = queryExecute("SELECT pc.PageCollectionId, pc.Title
			FROM PageCollectionMemberLookup pcm
			INNER JOIN PageCollection pc ON pc.PageCollectionId = pcm.PageCollectionRef
			WHERE pcm.PostRef = :postId", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		cfloop(query="Data") {
			arrayAppend(result, {pageCollectionId: Data.PageCollectionId, title: Data.Title});
		}
		return result;
	}

	public boolean function setPageCollectionsForPost(required numeric postId, string pageCollectionIdList="") output="false" hint="Saves the multi-select of which Page Collection(s) a Page belongs to, from the Page editor - replaces the post's whole membership list wholesale (unlike addPagesToPageCollection, which is additive-only)." {
		var previousCollections = getPageCollectionsForPost(arguments.postId);
		var previousCollectionIdList = "";
		var oneOldCollection = "";
		var oneOldCollectionId = "";
		var oneNewCollectionId = "";
		var maxOrderQuery = "";
		var maxSortOrder = 0;
		for (oneOldCollection in previousCollections) {
			previousCollectionIdList = listAppend(previousCollectionIdList, oneOldCollection.pageCollectionId);
		}
		transaction {
			queryExecute("DELETE FROM PageCollectionMemberLookup
				WHERE PostRef = :postId", { postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
			cfloop(list=arguments.pageCollectionIdList, index="oneNewCollectionId") {
				maxOrderQuery = queryExecute("SELECT MAX(SortOrder) AS MaxSortOrder FROM PageCollectionMemberLookup
					WHERE PageCollectionRef = :oneNewCollectionId", { oneNewCollectionId = { value = oneNewCollectionId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
				maxSortOrder = isNull(maxOrderQuery.MaxSortOrder) ? -1 : val(maxOrderQuery.MaxSortOrder);
				queryExecute("INSERT INTO PageCollectionMemberLookup (#application.sqlDate#, PostRef, PageCollectionRef, SortOrder)
					VALUES (
						:now,
						:postId,
						:oneNewCollectionId,
						:maxSortOrder1
					)", {
					now = { value = now(), cfsqltype = "cf_sql_timestamp" },
					postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" },
					oneNewCollectionId = { value = oneNewCollectionId, cfsqltype = "cf_sql_integer" },
					maxSortOrder1 = { value = maxSortOrder + 1, cfsqltype = "cf_sql_integer" }
				}, { datasource = application.dsn });
			}
		}
		// A collection this post just left may have dropped under the 2-page minimum.
		cfloop(list=previousCollectionIdList, index="oneOldCollectionId") {
			if (not listFind(arguments.pageCollectionIdList, oneOldCollectionId)) {
				checkAndDissolveIfUnderMinimum(oneOldCollectionId);
			}
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return true;
	}

	public boolean function addPagesToPageCollection(required numeric pageCollectionId, string postIdList="") output="false" hint="Adds one or more Pages to a Page Collection - additive only, never touches a Page's other Collection memberships, silently skips anything already a member (safe to submit twice)." {
		var onePostId = "";
		var existingCheck = "";
		var maxOrderQuery = "";
		var maxSortOrder = 0;
		transaction {
			cfloop(list=arguments.postIdList, index="onePostId") {
				existingCheck = queryExecute("SELECT PageCollectionMemberLookupId FROM PageCollectionMemberLookup
					WHERE PageCollectionRef = :pageCollectionId
					AND PostRef = :onePostId", {
					pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" },
					onePostId = { value = onePostId, cfsqltype = "cf_sql_integer" }
				}, { datasource = application.dsn });
				if (existingCheck.recordCount eq 0) {
					maxOrderQuery = queryExecute("SELECT MAX(SortOrder) AS MaxSortOrder FROM PageCollectionMemberLookup
						WHERE PageCollectionRef = :pageCollectionId", { pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
					maxSortOrder = isNull(maxOrderQuery.MaxSortOrder) ? -1 : val(maxOrderQuery.MaxSortOrder);
					queryExecute("INSERT INTO PageCollectionMemberLookup (#application.sqlDate#, PostRef, PageCollectionRef, SortOrder)
						VALUES (
							:now,
							:onePostId,
							:pageCollectionId,
							:maxSortOrder1
						)", {
						now = { value = now(), cfsqltype = "cf_sql_timestamp" },
						onePostId = { value = onePostId, cfsqltype = "cf_sql_integer" },
						pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" },
						maxSortOrder1 = { value = maxSortOrder + 1, cfsqltype = "cf_sql_integer" }
					}, { datasource = application.dsn });
				}
			}
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return true;
	}

	public array function getPageCollectionMembers(required numeric pageCollectionId) output="false" hint="A Page Collection's member Pages, in their stored display order." {
		var Data = "";
		var result = [];
		Data = queryExecute("SELECT p.PostId, p.Title
			FROM PageCollectionMemberLookup pcm
			INNER JOIN Post p ON p.PostId = pcm.PostRef
			WHERE pcm.PageCollectionRef = :pageCollectionId
			
			ORDER BY pcm.SortOrder ASC, pcm.PageCollectionMemberLookupId ASC", { pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		cfloop(query="Data") {
			arrayAppend(result, {postId: Data.PostId, title: Data.Title});
		}
		return result;
	}

	public array function getRelatedPagesByCollection(required numeric postId) output="false" hint="Related Pages for a Page editor/single-page view, sourced from Page Collection membership rather than a manually-curated relation like getRelatedPosts(). A Page in more than one Collection gets the combined, deduplicated member list from ALL of them. A Page in no Collection returns an empty array (no fallback). No cap for now - a Collection is a deliberate, curated grouping, not an algorithmic match that could grow unbounded; revisit with a simple LIMIT if a real Collection ever gets unwieldy." {
		var collections = getPageCollectionsForPost(arguments.postId);
		var result = [];
		var seenPostIds = {};
		var oneCollection = "";
		var members = "";
		var oneMember = "";
		// Exclude the page itself from its own related-pages list.
		seenPostIds[arguments.postId] = true;
		for (oneCollection in collections) {
			members = getPageCollectionMembers(oneCollection.pageCollectionId);
			for (oneMember in members) {
				if (not structKeyExists(seenPostIds, oneMember.postId)) {
					seenPostIds[oneMember.postId] = true;
					arrayAppend(result, {PostId: oneMember.postId});
				}
			}
		}
		return result;
	}

	public boolean function savePageCollectionMemberOrder(required numeric pageCollectionId, required string postIdOrderedList) output="false" hint="Saves a new drag-and-drop member order, from Configure Page Collections." {
		var postId = "";
		var i = -1;
		transaction {
			cfloop(list=arguments.postIdOrderedList, index="postId") {
				i = i + 1;
				queryExecute("UPDATE PageCollectionMemberLookup
					SET SortOrder = :i
					WHERE PageCollectionRef = :pageCollectionId
					AND PostRef = :postId", {
					i = { value = i, cfsqltype = "cf_sql_integer" },
					pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" },
					postId = { value = postId, cfsqltype = "cf_sql_integer" }
				}, { datasource = application.dsn });
			}
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return true;
	}

	public boolean function savePageCollectionHeroImage(required numeric pageCollectionId, required string heroImageUrl) output="false" hint="Updates just the Hero Image field on a Page Collection - used by the generic image-upload editor's pageCollectionHero branch." {
		var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId);
		transaction {
			pc.setHeroImageUrl(arguments.heroImageUrl);
			EntitySave(pc);
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return true;
	}

	public boolean function savePageCollectionHeroGradient(required numeric pageCollectionId, required string heroGradient, string heroOverlayText="", string heroOverlayTextColor="") output="false" hint="Updates the Hero Gradient (+ optional overlay text/color) fields on a Page Collection - used by
			gradientEditor.cfm's pageCollection save path. Clears HeroImageUrl so the two plain-string hero options
			(uploaded image vs. picked gradient) can't both be set at once and fight over which one renders - see
			admin/loadPreview.cfm's previewId=2 priority chain. Does not touch EnclosureMedia/Map/Carousel, same as
			savePageCollectionHeroImage above - those still take priority in the render chain if present." {
		// One pipeline for every hero (2026-12-09, models/services/Heroes.cfc): the gradient takes the place of every other hero, as on a post.
		variables.blog.heroes.saveGradient(owner = variables.blog.heroes.getOwner("pageCollection", arguments.pageCollectionId), heroGradient = arguments.heroGradient,
			keepHeroText = false, heroText = { heading: arguments.heroOverlayText, colour: arguments.heroOverlayTextColor });
		return true;
	}

	public array function getPagesForDropdown() output="false" hint="Every Page (IsPage=1, not removed), alphabetical - for the Homepage/Add-Pages pickers." {
		var Data = [];
		var result = [];
		var i = 0;
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Post.PostId as PostId,
				Post.Title as Title
				)
				FROM Post as Post
				WHERE Post.IsPage = ");
			cfqueryparam(value="1", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY Post.Title ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		cfloop(from="1", to=arrayLen(Data), index="i") {
			arrayAppend(result, {postId: Data[i]["PostId"], title: Data[i]["Title"]});
		}
		return result;
	}

	public numeric function getPageCollectionByAlias(required string alias) output="false" hint="Returns the matching visible Page Collection's id for a single-segment URL alias, or 0 if none matches (including one that exists but isn't visible yet)." {
		var Data = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (PageCollectionId as PageCollectionId)
				FROM PageCollection as PageCollection
				WHERE CollectionAlias = ");
			cfqueryparam(value=arguments.alias, cfsqltype="cf_sql_varchar", maxlength="100");
			writeOutput(" AND PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data) and isPageCollectionVisible(Data[1]["PageCollectionId"])) {
			return Data[1]["PageCollectionId"];
		}
		return 0;
	}

	public boolean function checkAndDissolveIfUnderMinimum(required numeric pageCollectionId) output="false" hint="If a Collection has dropped under its required minimum (2 members normally, 1 for a cross-link Collection - see getPageCollectionRequiredMinimum()), dissolve it: delete the Collection (its own address just stops working, no redirect kept) and queue a one-time admin notice explaining why." {
		var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId);
		var memberCount = 0;
		var requiredMinimum = 2;
		var members = "";
		var remainingTitle = "";
		var message = "";
		var remainingCollectionIdList = "";
		var oneRemainingCollectionId = "";
		if (not isObject(pc)) {
			return false;
		}
		requiredMinimum = getPageCollectionRequiredMinimum(arguments.pageCollectionId);
		memberCount = getPageCollectionMemberCount(arguments.pageCollectionId);
		if (memberCount gte requiredMinimum) {
			return false;
		}
		if (requiredMinimum eq 2 and memberCount eq 1) {
			// The "2 needed, 1 left" case has a natural fallback (the one remaining page) to point the visitor at - not
			// true for a cross-link Collection needing just 1, which has no remaining page to redirect to when it dissolves.
			members = getPageCollectionMembers(arguments.pageCollectionId);
			remainingTitle = members[1].title;
			message = "A page collection needs at least two pages. Since '" & pc.getTitle() & "' only had one left, it was removed, and its old address no longer works - visitors go straight to " & remainingTitle & "'s own address now.";
		} else if (requiredMinimum eq 1) {
			message = "A cross-link page collection needs at least one page. Since '" & pc.getTitle() & "' had none left, it was removed.";
		} else {
			message = "A page collection needs at least two pages. Since '" & pc.getTitle() & "' had none left, it was removed.";
		}
		// If this dissolved Collection was featured on the homepage, drop just this id from the list rather than resetting the whole homepage - Pages and Blog Posts sections (if on) are independent and should keep running.
		if (application.BlogOptionDbObj.getHomepageShowCollections() and listFindNoCase(application.BlogOptionDbObj.getHomepageCollectionIdList(), arguments.pageCollectionId)) {
			cfloop(list=application.BlogOptionDbObj.getHomepageCollectionIdList(), index="oneRemainingCollectionId") {
				if (oneRemainingCollectionId neq arguments.pageCollectionId) {
					remainingCollectionIdList = listAppend(remainingCollectionIdList, oneRemainingCollectionId);
				}
			}
			saveHomepageSettings(
				showPages = application.BlogOptionDbObj.getHomepageShowPages(),
				pageIdList = application.BlogOptionDbObj.getHomepagePageIdList(),
				showCollections = len(remainingCollectionIdList) gt 0,
				collectionIdList = remainingCollectionIdList,
				showBlogPosts = application.BlogOptionDbObj.getHomepageShowBlogPosts());
		}
		transaction {
			queryExecute("INSERT INTO PageCollectionDissolveNotice (BlogRef, Message, Created, Dismissed)
				VALUES (
					:getBlogId,
					:message,
					:now,
					0
				)", {
				getBlogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
				message = { value = message, cfsqltype = "cf_sql_nvarchar" },
				now = { value = now(), cfsqltype = "cf_sql_timestamp" }
			}, { datasource = application.dsn });
		}
		deletePageCollection(arguments.pageCollectionId);
		return true;
	}

	public struct function getAndDismissPendingDissolveNotices() output="false" hint="Called once when the admin UI loads. Returns every undismissed dissolve notice, combined into a single message (per the 'only pop up once, batched not stacked' decision), and marks them dismissed so they never show again." {
		var q = "";
		var messages = [];
		var combined = "";
		q = queryExecute("SELECT PageCollectionDissolveNoticeId, Message
			FROM PageCollectionDissolveNotice
			WHERE BlogRef = :getBlogId
			AND Dismissed = 0
			ORDER BY Created", { getBlogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		// Built with explicit lowercase bracket keys, not {hasNotice:...} struct-literal syntax - Lucee uppercases bare struct-literal keys (HASNOTICE/MESSAGE) when serializing to JSON for the AJAX caller in configurePageCollections.cfm, which reads response.hasNotice/response.message with case-sensitive JS property access.
		if (q.recordCount eq 0) {
			var emptyResult = {};
			emptyResult["hasNotice"] = false;
			emptyResult["message"] = "";
			return emptyResult;
		}
		cfloop(query="q") {
			arrayAppend(messages, Message);
		}
		combined = arrayToList(messages, chr(10) & chr(10));
		queryExecute("UPDATE PageCollectionDissolveNotice
			SET Dismissed = 1
			WHERE BlogRef = :getBlogId
			AND Dismissed = 0", { getBlogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" } }, { datasource = application.dsn });
		var result = {};
		result["hasNotice"] = true;
		result["message"] = combined;
		return result;
	}

	public struct function getHomepageSettings() output="false" hint="For Configure Homepage: the current additive section toggles/lists, plus a plain-language description of what's live right now." {
		// A blog from before 4.8 has nothing saved here until Configure Homepage is used (2026-12-02): that is the latest posts, as on a new blog.
		var showPages = application.BlogOptionDbObj.getHomepageShowPages();
		if (isNull(showPages)) {
			showPages = false;
		}
		var pageIdList = application.BlogOptionDbObj.getHomepagePageIdList();
		if (isNull(pageIdList)) {
			pageIdList = "";
		}
		var showCollections = application.BlogOptionDbObj.getHomepageShowCollections();
		if (isNull(showCollections)) {
			showCollections = false;
		}
		var collectionIdList = application.BlogOptionDbObj.getHomepageCollectionIdList();
		if (isNull(collectionIdList)) {
			collectionIdList = "";
		}
		var showBlogPosts = application.BlogOptionDbObj.getHomepageShowBlogPosts();
		if (isNull(showBlogPosts)) {
			showBlogPosts = true;
		}
		var post = "";
		var pc = "";
		var previewAbout = [];
		// Site Wizard's preview (2026-10-20): a signed-in owner's ?previewHome=posts|featured|about shows that layout without saving it.
		if (isDefined("url.previewHome") and isSimpleValue(url.previewHome) and listFind("posts,featured,about", url.previewHome) and application.Udf.isLoggedIn()) {
			previewAbout = ormExecuteQuery("SELECT PostId FROM Post WHERE Title = 'About' AND IsPage = :isPage AND Remove = :removed ORDER BY PostId", { isPage = true, removed = false });
			showCollections = false;
			collectionIdList = "";
			if (url.previewHome eq "posts" or not arrayLen(previewAbout)) {
				showPages = false;
				pageIdList = "";
				showBlogPosts = true;
			} else {
				showPages = true;
				pageIdList = previewAbout[1];
				showBlogPosts = url.previewHome eq "featured";
			}
		}
		// Configure Homepage's Preview (2026-12-11, owner): the window's unsaved sections, for a signed-in admin (HomeSeo.isHomePreview).
		var homePreview = false;
		try { homePreview = variables.blog.getHomeSeo().isHomePreview(); } catch (any cfcatch) {}
		if (homePreview) {
			showPages = variables.blog.getHomeSeo().previewValue("homePreviewShowPages").value eq "true";
			pageIdList = showPages ? reReplace(reReplace(variables.blog.getHomeSeo().previewValue("homePreviewPageIdList").value, "[^0-9,]", "", "all"), ",+", ",", "all") : "";
			showCollections = variables.blog.getHomeSeo().previewValue("homePreviewShowCollections").value eq "true";
			collectionIdList = showCollections ? reReplace(reReplace(variables.blog.getHomeSeo().previewValue("homePreviewCollectionIdList").value, "[^0-9,]", "", "all"), ",+", ",", "all") : "";
			showBlogPosts = variables.blog.getHomeSeo().previewValue("homePreviewShowBlogPosts").value eq "true";
			pageIdList = reReplace(pageIdList, "^,|,$", "", "all");
			collectionIdList = reReplace(collectionIdList, "^,|,$", "", "all");
		}
		var oneId = "";
		var pageTitles = "";
		var collectionTitles = "";
		var textParts = [];
		// The single-page override: if this is the ONLY thing enabled and there's exactly one Page, that Page IS the
		// homepage (index.cfm handles the actual override - this just describes it in plain language too).
		if (showPages and listLen(pageIdList) eq 1) {
			post = entityLoadByPK("Post", pageIdList);
			return { showPages: showPages, pageIdList: pageIdList, showCollections: showCollections, collectionIdList: collectionIdList, showBlogPosts: showBlogPosts, currentText: isObject(post) ? "the page '" & post.getTitle() & "'" : "the latest posts" };
		}
		if (showPages and listLen(pageIdList) gt 1) {
			cfloop(list=pageIdList, index="oneId") {
				post = entityLoadByPK("Post", oneId);
				if (isObject(post)) {
					pageTitles = listAppend(pageTitles, "'" & post.getTitle() & "'");
				}
			}
			if (len(pageTitles)) {
				arrayAppend(textParts, listLen(pageIdList) & " featured pages (" & pageTitles & ")");
			}
		}
		if (showCollections and len(collectionIdList)) {
			cfloop(list=collectionIdList, index="oneId") {
				pc = entityLoadByPK("PageCollection", oneId);
				if (isObject(pc) and isPageCollectionVisible(oneId)) {
					collectionTitles = listAppend(collectionTitles, "'" & pc.getTitle() & "'");
				}
			}
			if (len(collectionTitles)) {
				arrayAppend(textParts, listLen(collectionIdList) & " featured collections (" & collectionTitles & ")");
			}
		}
		if (showBlogPosts) {
			arrayAppend(textParts, "the latest blog posts");
		}
		return { showPages: showPages, pageIdList: pageIdList, showCollections: showCollections, collectionIdList: collectionIdList, showBlogPosts: showBlogPosts, currentText: arrayLen(textParts) ? arrayToList(textParts, ", then ") : "the latest posts" };
	}

	public struct function getFrontPageStatus(required numeric postId) output="false" hint="After a post or page is released (2026-10-21, owner): whether it shows on the homepage, in a sentence for the post editor. Empty when it isn't live yet (not released, removed, or scheduled for later)." {
		var post = entityLoadByPK("Post", arguments.postId);
		var settings = "";
		var noun = "";
		var anySection = false;
		var collection = "";
		var summary = "";
		var summaryParts = [];
		if (not isObject(post) or not post.getReleased() or post.getRemove()) {
			return {};
		}
		if (not isNull(post.getDatePosted()) and isDate(post.getDatePosted()) and post.getDatePosted() gt variables.blog.blogNow()) {
			return {};
		}
		settings = getHomepageSettings();
		noun = post.getIsPage() ? "page" : "post";
		anySection = settings.showPages or settings.showCollections or settings.showBlogPosts;
		if (post.getIsPage()) {
			if (settings.showPages and listFind(settings.pageIdList, arguments.postId)) {
				if (listLen(settings.pageIdList) eq 1 and not settings.showBlogPosts and not settings.showCollections) {
					return { "onFrontPage": "yes", "message": "Your page is live, and it's your homepage." };
				}
				return { "onFrontPage": "yes", "message": "Your page is live, and it's featured on your homepage." };
			}
			if (settings.showCollections) {
				for (collection in getPageCollectionsForPost(arguments.postId)) {
					if (listFind(settings.collectionIdList, collection.pageCollectionId)) {
						return { "onFrontPage": "yes", "message": "Your page is live, and it's on your homepage in the '" & collection.title & "' collection." };
					}
				}
			}
		} else if (not anySection or settings.showBlogPosts) {
			// Nothing chosen is the plain blog listing, which shows the newest posts too.
			return { "onFrontPage": "yes", "message": "Your post is live, and it's on your homepage with your latest posts." };
		}
		// What the homepage shows, in counts like Configure Homepage's own summary (the titles of every featured collection made it too long).
		if (settings.showPages and listLen(settings.pageIdList) eq 1) {
			summary = settings.currentText;
		} else {
			if (settings.showPages and listLen(settings.pageIdList)) {
				arrayAppend(summaryParts, listLen(settings.pageIdList) & " featured pages");
			}
			if (settings.showCollections and listLen(settings.collectionIdList)) {
				arrayAppend(summaryParts, listLen(settings.collectionIdList) & " featured " & (listLen(settings.collectionIdList) eq 1 ? "collection" : "collections"));
			}
			if (settings.showBlogPosts) {
				arrayAppend(summaryParts, "the latest blog posts");
			}
			summary = arrayToList(summaryParts, ", then ");
		}
		// Say what Yes does (2026-11-11, owner 11-08: Yes opened Configure Homepage and nothing said where the page goes). "open" is what
		// Configure Homepage starts with: the page picked under Featured Pages, or Blog Posts checked.
		if (post.getIsPage()) {
			return { "onFrontPage": "no", "open": arguments.postId, "message": "Your page is live, but it isn't on your homepage, which shows " & summary & ". Yes opens Configure Homepage with your page picked under Featured Pages; click Save there to add it. Add it to your homepage?" };
		}
		return { "onFrontPage": "no", "open": "blogPosts", "message": "Your post is live, but it isn't on your homepage, which shows " & summary & ". Yes opens Configure Homepage with Blog Posts checked; click Save there to show your latest posts. Show them on your homepage?" };
	}

	public boolean function saveHomepageSettings(boolean showPages="false", string pageIdList="" hint="Comma separated, ORDERED list of PostIds. Ignored (saved empty) when showPages is false.", boolean showCollections="false", string collectionIdList="" hint="Comma separated, ORDERED list of PageCollectionIds. Ignored (saved empty) when showCollections is false.", boolean showBlogPosts="false") output="false" hint="Saves the Configure Homepage picker - three independently toggled, additive sections. Every Page Collection selected must already have 2+ members - it must already be visible to be selectable here." {
		var safePageIdList = arguments.showPages ? arguments.pageIdList : "";
		var safeCollectionIdList = arguments.showCollections ? arguments.collectionIdList : "";
		var oneCollectionId = "";
		if (arguments.showPages and not len(safePageIdList)) {
			// The picker asked to show Pages but sent nothing to show - refuse rather than silently turning the toggle into a no-op the admin wouldn't understand.
			return false;
		}
		if (arguments.showCollections) {
			if (not len(safeCollectionIdList)) {
				return false;
			}
			// Refuse the whole save if ANY selected Collection isn't visible yet (fewer than 2 members) - rather than silently dropping it, since that's not what the admin asked for.
			cfloop(list=safeCollectionIdList, index="oneCollectionId") {
				if (not isPageCollectionVisible(oneCollectionId)) {
					return false;
				}
			}
		}
		// Update via the entity's own setters + EntitySave on a freshly-loaded instance, not the long-lived application.BlogOptionDbObj directly and not raw SQL - see checkAndDissolveIfUnderMinimum's own notes on why (stale in-request reads with raw SQL, NonUniqueObjectException with the shared instance directly).
		transaction {
			var freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
			freshBlogOption.setHomepageShowPages(arguments.showPages);
			freshBlogOption.setHomepagePageIdList(safePageIdList);
			freshBlogOption.setHomepageShowCollections(arguments.showCollections);
			freshBlogOption.setHomepageCollectionIdList(safeCollectionIdList);
			freshBlogOption.setHomepageShowBlogPosts(arguments.showBlogPosts);
			EntitySave(freshBlogOption);
		}
		// Now that the save has committed, refresh the shared application-scoped copy so other code reading it in this same request (or before the next reinit) sees the new value.
		application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
		// Configure Homepage's toggles/picks drive curatedHomepageContentHtml.cfm's Featured Pages/Collections
		// sections, the Blog Posts row budget (so the "All Blogs" cache too), and pageCollectionListContentHtml.cfm's
		// curated branch - flush them all now rather than waiting for their 24h timeout.
		variables.blog.flushGalaxieCache('pageCollection');
		return true;
	}

	public array function getPageCollectionsForGrid() output="false" hint="Grid-shaped version of getAllPageCollections() - PascalCase Map fields (matching every other *ForGrid function's output shape, e.g. getPostsForGrid/getCategoriesForGrid) plus a computed Status column, for Configure Page Collections' Kendo/jsGrid pair." {
		var Data = [];
		var result = [];
		var i = 0;
		var oneMemberCount = 0;
		var oneRequiredMinimum = 2;
		var oneNeeded = 0;
		var oneRow = {};
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PageCollectionId as PageCollectionId,
				Title as Title,
				Description as Description,
				HeroImageUrl as HeroImageUrl,
				ExternalUrl as ExternalUrl,
				Created as Created
				)
				FROM PageCollection as PageCollection
				WHERE PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY Title ASC ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Explicit bracket-notation keys, not {PascalCase: ...} struct-literal syntax - Lucee uppercases bare
		// struct-literal keys when serializing to JSON, which breaks the grids' case-sensitive JS field access
		// (same lesson as getAndDismissPendingDissolveNotices/getHomepageSettings, confirmed the hard way here via
		// a live grid showing "undefined" in every cell until this was fixed).
		cfloop(from="1", to=arrayLen(Data), index="i") {
			oneMemberCount = getPageCollectionMemberCount(Data[i]["PageCollectionId"]);
			oneRequiredMinimum = len(Data[i]["ExternalUrl"]) ? 1 : 2;
			oneNeeded = oneRequiredMinimum - oneMemberCount;
			oneRow = {};
			oneRow["PageCollectionId"] = Data[i]["PageCollectionId"];
			oneRow["Title"] = Data[i]["Title"];
			oneRow["Description"] = Data[i]["Description"];
			oneRow["HeroImageUrl"] = Data[i]["HeroImageUrl"];
			oneRow["ExternalUrl"] = Data[i]["ExternalUrl"];
			oneRow["MemberCount"] = oneMemberCount;
			oneRow["Status"] = (oneMemberCount gte oneRequiredMinimum) ? "Live" : "Needs " & oneNeeded & " more page" & (oneNeeded neq 1 ? "s" : "");
			oneRow["Created"] = Data[i]["Created"];
			arrayAppend(result, oneRow);
		}
		return result;
	}

	public array function getPageCollectionByPageCollectionId(required numeric pageCollectionId) output="false" hint="Same shape/field names as getPostByPostId's enclosure-related fields (MediaId, MediaUrl, MediaPath,
			MediaType, MimeType, EnclosureMapId, EnclosureCarouselId, ProviderVideoId, MediaVideoCoverUrl,
			MediaVideoVttFileUrl), so enclosureImageEditor.cfm and azureMap.cfm can read either a Post or a Page
			Collection through the exact same getPost[1][...] code without branching on every field access." {
		var Data = [];
		var heroRows = [];
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				pc.PageCollectionId as PageCollectionId,
				pc.Title as Title,
				pc.Description as Description,
				Enclosure.MediaId as MediaId,
				Enclosure.MediaTitle as MediaTitle,
				Enclosure.MediaPath as MediaPath,
				Enclosure.MediaUrl as MediaUrl,
				Enclosure.MediaThumbnailUrl as MediaThumbnailUrl,
				Enclosure.MediaHeight as MediaHeight,
				Enclosure.MediaSize as MediaSize,
				Enclosure.MediaVideoCoverUrl as MediaVideoCoverUrl,
				Enclosure.MediaVideoVttFileUrl as MediaVideoVttFileUrl,
				Enclosure.ProviderVideoId as ProviderVideoId,
				EnclosureMap.MapId as EnclosureMapId,
				EnclosureCarousel.CarouselId as EnclosureCarouselId,
				MediaType.MediaTypeName as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeTypeName as MimeType
				)
				FROM PageCollection as pc
				LEFT JOIN pc.EnclosureMedia as Enclosure
				LEFT JOIN Enclosure.MediaTypeRef as MediaType
				LEFT JOIN Enclosure.MimeTypeRef as MimeType
				LEFT JOIN pc.EnclosureMap as EnclosureMap
				LEFT JOIN pc.EnclosureCarousel as EnclosureCarousel
				WHERE pc.PageCollectionId = ");
			cfqueryparam(value=arguments.pageCollectionId, cfsqltype="cf_sql_integer");
		}
		// TEMPORARY (2026-12-27): until bx-orm lifts its 33-name limit. The hero's values, in a query of their own (addToRows).
		// Undo: git revert of this commit puts them back in the query above.
		if (arrayLen(Data)) {
			cfquery(name="heroRows", dbtype="hql") {
				writeOutput(" SELECT new Map (
				pc.PageCollectionId as PageCollectionId,
				pc.HeroImageUrl as HeroImageUrl,
				pc.HeroGradient as HeroGradient,
				pc.HeroOverlayText as HeroOverlayText,
				pc.HeroOverlayTextColor as HeroOverlayTextColor,
				pc.HeroOverlayFont as HeroOverlayFont,
				pc.HeroOverlayFontSize as HeroOverlayFontSize,
				pc.HeroOverlaySubText as HeroOverlaySubText,
				pc.HeroOverlayFontSizePhone as HeroOverlayFontSizePhone,
				pc.HeroOverlayShadow as HeroOverlayShadow,
				pc.HeroOverlayShadowColor as HeroOverlayShadowColor,
				pc.HeroOverlayGlowColor as HeroOverlayGlowColor,
				pc.HeroOverlayGlowOpacity as HeroOverlayGlowOpacity,
				pc.HeroOverlayGlowSoftness as HeroOverlayGlowSoftness,
				pc.HeroStyle as HeroStyle,
				pc.HeroTextMotion as HeroTextMotion,
				pc.HeroAnimationEffect as HeroAnimationEffect,
				pc.HeroAnimationOptions as HeroAnimationOptions,
				pc.HeroCoverImageUrl as HeroCoverImageUrl,
				pc.HeroScene as HeroScene
				)
				FROM PageCollection as pc
				WHERE pc.PageCollectionId = ");
				cfqueryparam(value=arguments.pageCollectionId, cfsqltype="cf_sql_integer");
			}
			addToRows(Data, heroRows, "PageCollectionId");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		// Every LEFT JOINed column above is a true SQL/Java null when this Page Collection has no
		// Enclosure/Map/Carousel row yet (the common case - a fresh collection). Adobe ColdFusion's
		// cfset x = nullValue does not create the variable "x" at all (unlike Lucee), so a caller doing
		// cfset mediaUrl = getPost[1]["MediaUrl"] on an untouched raw null throws "Variable MEDIAURL is undefined"
		// the moment it's read - normalize every field to '' here (empty string reads as "no value" everywhere this
		// result is consumed, e.g. len(enclosureMapId), matching Post's own convention) so this is a true drop-in
		// replacement for getPostByPostId's enclosure fields regardless of engine.
		var normalizedFields = ["MediaId","MediaTitle","MediaPath","MediaUrl","MediaThumbnailUrl","MediaHeight","MediaSize","MediaVideoCoverUrl","MediaVideoVttFileUrl","ProviderVideoId","EnclosureMapId","EnclosureCarouselId","MediaType","MimeTypeId","MimeType","HeroImageUrl","HeroGradient","HeroOverlayText","HeroOverlayTextColor","HeroOverlayFont","HeroOverlayFontSize","HeroOverlaySubText","HeroOverlayFontSizePhone","HeroOverlayShadow","HeroOverlayShadowColor","HeroOverlayGlowColor","HeroOverlayGlowOpacity","HeroOverlayGlowSoftness","HeroStyle","HeroTextMotion","HeroAnimationEffect","HeroAnimationOptions","HeroCoverImageUrl","HeroScene"];
		if (arrayLen(Data)) {
			for (fieldName in normalizedFields) {
				if (not structKeyExists(Data[1], fieldName) or isNull(Data[1][fieldName])) {
					Data[1][fieldName] = "";
				}
			}
			/* The hero pipeline reads a collection the way it reads a post (2026-12-09, models/services/Heroes.cfc): what it is, and the
			post-only columns it looks for, as a post with nothing in them. A moving hero is named in a post's header; a collection keeps
			its scene in HeroScene, written here as the same directive so Hero.cfc finds it the same way. */
			// A collection made before its hero was a Media record has only the plain HeroImageUrl: that is its picture.
			if (not len(Data[1]["MediaUrl"]) and not len(Data[1]["MediaPath"]) and len(Data[1]["HeroImageUrl"])) {
				Data[1]["MediaUrl"] = Data[1]["HeroImageUrl"];
				Data[1]["MediaType"] = "Image";
			}
			Data[1]["OwnerType"] = "pageCollection";
			Data[1]["OwnerId"] = Data[1]["PageCollectionId"];
			Data[1]["PostId"] = 0;
			Data[1]["IsPage"] = false;
			Data[1]["PostHeader"] = len(Data[1]["HeroScene"]) ? "<galaxieScene>" & Data[1]["HeroScene"] & "</galaxieScene>" : "";
		}
		return Data;
	}

	public struct function removePageFromPageCollection(required numeric pageCollectionId, required numeric postId) output="false" hint="Takes one Page out of one Page Collection, from the Remove button on the Page Collection Detail window. The Page itself and its other Collection memberships are not touched. If that leaves the Collection under its required minimum (see getPageCollectionRequiredMinimum()), it is dissolved the same way setPageCollectionsForPost does it, and the notice that queues is returned here and marked shown, since the admin is looking at the window right now." {
		var result = {};
		var notice = "";
		result["removed"] = false;
		result["dissolved"] = false;
		result["message"] = "";
		if (not isObject(entityLoadByPK("PageCollection", arguments.pageCollectionId))) {
			return result;
		}
		transaction {
			queryExecute("DELETE FROM PageCollectionMemberLookup
				WHERE PageCollectionRef = :pageCollectionId
				AND PostRef = :postId", {
				pageCollectionId = { value = arguments.pageCollectionId, cfsqltype = "cf_sql_integer" },
				postId = { value = arguments.postId, cfsqltype = "cf_sql_integer" }
			}, { datasource = application.dsn });
		}
		result["removed"] = true;
		if (checkAndDissolveIfUnderMinimum(arguments.pageCollectionId)) {
			result["dissolved"] = true;
			notice = getAndDismissPendingDissolveNotices();
			result["message"] = notice["message"];
		}
		variables.blog.flushGalaxieCache('pageCollection');
		return result;
	}

	public array function fixPageCollectionAliasClashes() output="false" hint="Gives a new alias to every Page Collection that shares its alias with a page that isn't removed, or with an older collection, and tells the admin once (the same one-time notice a dissolved collection uses). The page keeps its address, which is the one that worked. Returns what changed: an array of {title, oldAlias, newAlias}. Run once at each application start." {
		var changes = [];
		var collections = ormExecuteQuery("FROM PageCollection as PageCollection WHERE PageCollection.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ORDER BY PageCollectionId ASC");
		var pc = "";
		var oldAlias = "";
		var newAlias = "";
		var seenAliases = {};
		var change = "";
		var message = "";
		var sharedWith = "";
		for (pc in collections) {
			oldAlias = isNull(pc.getCollectionAlias()) ? "" : pc.getCollectionAlias();
			if (len(oldAlias) and (structKeyExists(seenAliases, oldAlias) or variables.blog.isAliasUsedByPage(oldAlias))) {
				sharedWith = structKeyExists(seenAliases, oldAlias) ? "collection" : "page";
				newAlias = variables.blog.makeUniqueAlias(oldAlias, "collection", pc.getPageCollectionId());
				transaction {
					pc.setCollectionAlias(newAlias);
					EntitySave(pc);
				}
				change = {};
				change["title"] = pc.getTitle();
				change["oldAlias"] = oldAlias;
				change["newAlias"] = newAlias;
				change["sharedWith"] = sharedWith;
				arrayAppend(changes, change);
				seenAliases[newAlias] = true;
			} else if (len(oldAlias)) {
				seenAliases[oldAlias] = true;
			}
		}
		if (arrayLen(changes)) {
			for (change in changes) {
				if (change["sharedWith"] eq "page") {
					message = "The page collection '" & change["title"] & "' had the same address as a page (/" & change["oldAlias"] & "), so its link opened the page instead. Its address is now /" & change["newAlias"] & ". The page keeps its own address.";
				} else {
					message = "The page collection '" & change["title"] & "' had the same address as an older page collection (/" & change["oldAlias"] & "), so its link opened the other one. Its address is now /" & change["newAlias"] & ".";
				}
				cflog(file="galaxieBlog", type="information", text=(request.galaxieLogSite ?: "") & "Page collection alias changed: #change['oldAlias']# -> #change['newAlias']#");
				transaction {
					queryExecute("INSERT INTO PageCollectionDissolveNotice (BlogRef, Message, Created, Dismissed)
						VALUES (
							:getBlogId,
							:message,
							:now,
							0
						)", {
						getBlogId = { value = application.BlogDbObj.getBlogId(), cfsqltype = "cf_sql_integer" },
						message = { value = message, cfsqltype = "cf_sql_nvarchar" },
						now = { value = now(), cfsqltype = "cf_sql_timestamp" }
					}, { datasource = application.dsn });
				}
			}
			variables.collectionAliasCache = structNew();
			variables.blog.flushGalaxieCache('all');
		}
		return changes;
	}

	// ********************************************************************************************
	//	The admin's page collection actions, for any caller (2026-12-09): they take the acting user (see galaxieServiceShared.cfm) and answer
	//	the same struct the browser got.
	// ********************************************************************************************

	public struct function setPageCollectionsForPostAs(required struct actor, required string postId, string pageCollectionIdList="") output="false" hint="Which page collections a page belongs to. { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		if (not variables.blog.users.mayEditPost(arguments.actor, arguments.postId)) {
			requireCapability(arguments.actor, "EditPost");
		}
		response[ "success" ] = setPageCollectionsForPost(val(arguments.postId), arguments.pageCollectionIdList);
		return response;
	}

	public struct function addPagesToPageCollectionAs(required struct actor, required string pageCollectionId, string postIdList="") output="false" hint="Adds pages to a page collection (others' memberships stay). { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		requireCapability(arguments.actor, "AddPost,EditPost");
		if (not len(arguments.postIdList)) {
			response[ "errorMessage" ] = "Choose at least one page.";
		} else {
			response[ "success" ] = addPagesToPageCollection(val(arguments.pageCollectionId), arguments.postIdList);
		}
		return response;
	}

	public struct function removePageFromPageCollectionAs(required struct actor, required string pageCollectionId, required string postId) output="false" hint="Takes a page out of a page collection. { success, dissolved, message, errorMessage }: dissolved when that left the collection under its minimum and it was deleted." {
		var response = { "success": false, "dissolved": false, "message": "", "errorMessage": "" };
		var removeResult = {};
		requireCapability(arguments.actor, "EditPost,ReleasePost");
		removeResult = removePageFromPageCollection(val(arguments.pageCollectionId), val(arguments.postId));
		response[ "success" ] = removeResult["removed"];
		response[ "dissolved" ] = removeResult["dissolved"];
		response[ "message" ] = removeResult["message"];
		if (not removeResult["removed"]) {
			response[ "errorMessage" ] = "This page collection no longer exists.";
		}
		return response;
	}

	public struct function savePageCollectionMemberOrderAs(required struct actor, required string pageCollectionId, required string postIdOrderedList) output="false" hint="Saves the order of a page collection's pages. { success, errorMessage }." {
		var response = { "success": false, "errorMessage": "" };
		requireCapability(arguments.actor, "EditPost,ReleasePost");
		response[ "success" ] = savePageCollectionMemberOrder(val(arguments.pageCollectionId), arguments.postIdOrderedList);
		return response;
	}

}
