<cfcomponent displayName="PageCollections" extends="GalaxieService" output="true" hint="Page collections, the menu and the homepage settings. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.pageCollections.">

		
	<!--- //******************************************************************************************************************
				Page Collections - a themed index linking out to two or more Pages (e.g. a Portfolio). Membership is
				decided from the Page side (see PageCollectionMemberLookup, managed via raw SQL rather than an ORM
				many-to-many - Post's own Categories/Tags many-to-many properties are inverse=true on both sides and
				silently do not persist through entity setters in this codebase). See [[front-page-page-groups-design-rethink]].
	//********************************************************************************************************************--->

	<cffunction name="savePageCollection" access="public" returnType="numeric" output="false"
			hint="Creates a new Page Collection (pageCollectionId=0) or updates an existing one's basic fields.">
		<cfargument name="pageCollectionId" type="numeric" required="false" default="0">
		<cfargument name="title" type="string" required="true">
		<cfargument name="description" type="string" required="false" default="">
		<cfargument name="heroImageUrl" type="string" required="false" hint="Omit to keep the current value - hero images are saved by savePageCollectionHeroImage, so callers that only edit other fields must not overwrite it.">
		<cfargument name="externalUrl" type="string" required="false" default="" hint="When set, this Collection is a pure cross-link - see PageCollection.cfc's own comment on ExternalUrl.">
		<cfargument name="menuOrder" type="string" required="false" default="" hint="Position in the top menu's collections menu. Blank keeps the current value.">
		<cfargument name="showInMenu" type="string" required="false" default="" hint="2026-10-10: true/false - list this collection in the top menu's collections menu. Blank keeps the current value.">
		<cfset var pc = "">
		<cftransaction>
			<cfif arguments.pageCollectionId eq 0>
				<cfset pc = entityNew("PageCollection")>
				<cfset pc.setBlogRef(application.BlogDbObj)>
				<!--- Never an alias a page or another collection already has (2026-12-08, see makeUniqueAlias). --->
				<cfset pc.setCollectionAlias(variables.blog.makeUniqueAlias(variables.blog.makeAlias(arguments.title), "collection"))>
				<cfset pc.setThemeRef(0)>
				<cfset pc.setCreated(now())>
				<!--- Never NULL: getAllPageCollections reads it, and on Lucee a NULL leaves the key out of its row (2026-12-08). --->
				<cfset pc.setHeroImageUrl("")>
			<cfelse>
				<cfset pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
			</cfif>
			<cfset pc.setTitle(arguments.title)>
			<cfset pc.setDescription(arguments.description)>
			<cfif isDefined("arguments.heroImageUrl")>
				<cfset pc.setHeroImageUrl(arguments.heroImageUrl)>
			</cfif>
			<cfset pc.setExternalUrl(arguments.externalUrl)>
			<cfif len(arguments.menuOrder)><cfset pc.setMenuOrder(val(arguments.menuOrder))></cfif>
			<cfif isBoolean(arguments.showInMenu)><cfset pc.setShowInMenu(arguments.showInMenu ? true : false)></cfif>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn pc.getPageCollectionId()>
	</cffunction>

	<!---//************************************************************************************************
			Top menu (2026-10-10, 4.8): the owner's own links in the Menu dropdown, the collections menu and its
			label, and the label of the single dropdown that combines Categories and Collections on phones. Used by
			includes/templates/content/header/navigationMenu.cfm and the admin site's Configure Menu window.
	//**************************************************************************************************--->

	<cffunction name="getMenuLinks" access="public" returnType="array" output="false"
			hint="The blog owner's own Menu links, in order: an array of {menuLinkId, label, linkUrl, newWindow}.">
		<cfset var links = []>
		<cfset var rows = ormExecuteQuery("FROM MenuLink WHERE BlogRef = :blogId ORDER BY SortOrder ASC, MenuLinkId ASC", { blogId = application.BlogDbObj.getBlogId() })>
		<cfset var row = "">
		<cfloop array="#rows#" index="row">
			<cfset arrayAppend(links, {
				menuLinkId: row.getMenuLinkId(),
				label: isNull(row.getLabel()) ? "" : row.getLabel(),
				linkUrl: isNull(row.getLinkUrl()) ? "" : row.getLinkUrl(),
				newWindow: (not isNull(row.getNewWindow()) and isBoolean(row.getNewWindow()) and row.getNewWindow())
			})>
		</cfloop>
		<cfreturn links>
	</cffunction>

	<cffunction name="getMenuLabels" access="public" returnType="struct" output="false"
			hint="The two top menu labels, with their defaults filled in: {collections ('Collections'), mobile ('Explore')}, and combined: true when Categories and the collections menu are one menu on computers too (Configure Menu, 2026-10-24).">
		<cfset var labels = { collections: "Collections", mobile: "Explore", combined: false }>
		<!--- A blog setting (application.events, as the Site Wizard's footer choice), not a column, so no database change. --->
		<cfif structKeyExists(application, "events")>
			<cfset labels.combined = application.events.getSetting(0, "menuCombined", "") eq "1">
		</cfif>
		<!--- isNull() first: on a row from before these columns existed the getter returns null, and on Lucee assigning
		null to a variable leaves it undefined. --->
		<cfif not isNull(application.BlogOptionDbObj.getCollectionsMenuLabel()) and len(trim(application.BlogOptionDbObj.getCollectionsMenuLabel()))>
			<cfset labels.collections = trim(application.BlogOptionDbObj.getCollectionsMenuLabel())>
		</cfif>
		<cfif not isNull(application.BlogOptionDbObj.getMobileMenuLabel()) and len(trim(application.BlogOptionDbObj.getMobileMenuLabel()))>
			<cfset labels.mobile = trim(application.BlogOptionDbObj.getMobileMenuLabel())>
		</cfif>
		<cfreturn labels>
	</cffunction>

	<cffunction name="getMenuCollections" access="public" returnType="array" output="false"
			hint="The Page Collections to list in the top menu: marked Show in Menu and live (enough member pages to have a working address), in Menu Order then title.">
		<cfset var menuCollections = []>
		<cfset var oneCollection = "">
		<cfloop array="#getAllPageCollections()#" index="oneCollection">
			<cfif oneCollection.showInMenu and oneCollection.visible>
				<cfset arrayAppend(menuCollections, oneCollection)>
			</cfif>
		</cfloop>
		<cfreturn menuCollections>
	</cffunction>

	<cffunction name="isSafeMenuLinkUrl" access="public" returnType="boolean" output="false"
			hint="A Menu link may be a web address (http/https), an address on this site (starting with /), or an email link (mailto:). Anything else - javascript: in particular - is refused.">
		<cfargument name="linkUrl" type="string" required="true">
		<cfreturn reFindNoCase("^(https?://|/|mailto:)", trim(arguments.linkUrl)) eq 1>
	</cffunction>

	<cffunction name="saveMenuSettings" access="public" returnType="struct" output="false"
			hint="Saves the Configure Menu window: replaces the owner's Menu links (in the given order) and saves the two labels. Returns {success, errorMessage}.">
		<cfargument name="links" type="array" required="true" hint="Array of structs: {label, linkUrl, newWindow}, in display order.">
		<cfargument name="collectionsMenuLabel" type="string" required="false" default="">
		<cfargument name="mobileMenuLabel" type="string" required="false" default="">
		<cfset var result = { success: false, errorMessage: "" }>
		<cfset var oneLink = "">
		<cfset var newLink = "">
		<cfset var position = 0>
		<cfset var freshBlogOption = "">
		<!--- Check everything before changing anything. --->
		<cfloop array="#arguments.links#" index="oneLink">
			<cfif not structKeyExists(oneLink, "label") or not len(trim(oneLink.label)) or not structKeyExists(oneLink, "linkUrl") or not len(trim(oneLink.linkUrl))>
				<cfset result.errorMessage = "Every link needs both a label and an address.">
				<cfreturn result>
			</cfif>
			<cfif not isSafeMenuLinkUrl(oneLink.linkUrl)>
				<cfset result.errorMessage = "The address for """ & oneLink.label & """ must start with http://, https://, / or mailto:.">
				<cfreturn result>
			</cfif>
		</cfloop>
		<cftransaction>
			<cfset ormExecuteQuery("DELETE FROM MenuLink WHERE BlogRef = :blogId", { blogId = application.BlogDbObj.getBlogId() })>
			<cfloop array="#arguments.links#" index="oneLink">
				<cfset position = position + 1>
				<cfset newLink = entityNew("MenuLink")>
				<cfset newLink.setBlogRef(application.BlogDbObj.getBlogId())>
				<cfset newLink.setLabel(left(trim(oneLink.label), 125))>
				<cfset newLink.setLinkUrl(left(trim(oneLink.linkUrl), 500))>
				<cfset newLink.setNewWindow(structKeyExists(oneLink, "newWindow") and isBoolean(oneLink.newWindow) and oneLink.newWindow)>
				<cfset newLink.setSortOrder(position)>
				<cfset newLink.setDate(variables.blog.blogNow())>
				<cfset EntitySave(newLink)>
			</cfloop>
			<cfset freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
			<cfset freshBlogOption.setCollectionsMenuLabel(left(trim(arguments.collectionsMenuLabel), 50))>
			<cfset freshBlogOption.setMobileMenuLabel(left(trim(arguments.mobileMenuLabel), 50))>
			<cfset EntitySave(freshBlogOption)>
		</cftransaction>
		<!--- Refresh the shared copy, same as saveHomepageSettings, then rebuild every cached menu. --->
		<cfset application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
		<cfset variables.blog.flushGalaxieCache('menu')>
		<cfset result.success = true>
		<cfreturn result>
	</cffunction>

	<cffunction name="deletePageCollection" access="public" returnType="boolean" output="false"
			hint="Deletes a Page Collection and its membership links. Member pages themselves are not affected.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfif not isObject(pc)>
			<cfreturn false>
		</cfif>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				DELETE FROM PageCollectionMemberLookup
				WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
			</cfquery>
			<cfset EntityDelete(pc)>
		</cftransaction>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPageCollectionMemberCount" access="public" returnType="numeric" output="false"
			hint="How many Pages currently belong to this Collection.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var Data = "">
		<cfquery name="Data" datasource="#application.dsn#">
			SELECT COUNT(*) AS MemberCount
			FROM PageCollectionMemberLookup
			WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
		</cfquery>
		<cfreturn val(Data.MemberCount)>
	</cffunction>

	<cffunction name="getPageCollectionRequiredMinimum" access="public" returnType="numeric" output="false"
			hint="How many member pages a Collection needs before it's visible/usable. Normally 2 (stops a Collection being used as a disguised single-page icon) - but only 1 for a cross-link Collection (ExternalUrl set), since that rationale doesn't apply to a deliberate external pointer.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfif isObject(pc) and len(pc.getExternalUrl())>
			<cfreturn 1>
		</cfif>
		<cfreturn 2>
	</cffunction>

	<cffunction name="isPageCollectionVisible" access="public" returnType="boolean" output="false"
			hint="A Collection only gets a working URL / is selectable in Configure Homepage once it has enough members - see getPageCollectionRequiredMinimum().">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfreturn getPageCollectionMemberCount(arguments.pageCollectionId) gte getPageCollectionRequiredMinimum(arguments.pageCollectionId)>
	</cffunction>

	<cffunction name="getAllPageCollections" access="public" returnType="array" output="false"
			hint="Every Page Collection for this blog, with member count and visibility computed, alphabetical by Title.">
		<cfset var Data = []>
		<cfset var result = []>
		<cfset var i = 0>
		<cfset var oneMemberCount = 0>
		<cfset var oneRequiredMinimum = 2>
		<cfset var oneNeeded = 0>
		<!--- 2026-10-10: try with the 4.8 ShowInMenu column first. If the database doesn't have it yet (the new code was
		uploaded before the ORM restart that adds it), run the same query without it rather than failing - this function
		feeds the top menu on every page, so a failure here took down the whole site on gregoryalexander.com. --->
		<cftry>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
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
					COALESCE(MenuOrder, 0) as MenuOrder,
					<!--- CASE rather than the bare column - rows from before this column existed are NULL, and Lucee with
					MySQL hands back true/false where Adobe ColdFusion gives 1/0. This is a plain 1 or 0 on both. --->
					CASE WHEN ShowInMenu = 1 THEN 1 ELSE 0 END as ShowInMenu
				)
				FROM PageCollection
				WHERE BlogRef = #application.BlogDbObj.getBlogId()#
				ORDER BY COALESCE(MenuOrder, 0) ASC, Title ASC
			</cfquery>
			<cfcatch type="any">
				<cfquery name="Data" dbtype="hql">
					SELECT new Map (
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
					FROM PageCollection
					WHERE BlogRef = #application.BlogDbObj.getBlogId()#
					ORDER BY COALESCE(MenuOrder, 0) ASC, Title ASC
				</cfquery>
			</cfcatch>
		</cftry>
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfset oneMemberCount = getPageCollectionMemberCount(Data[i]["PageCollectionId"])>
			<cfset oneRequiredMinimum = len(Data[i]["ExternalUrl"]) ? 1 : 2>
			<cfset oneNeeded = oneRequiredMinimum - oneMemberCount>
			<!--- HeroGradient/HeroOverlayText/HeroOverlayTextColor are newly added columns - any pre-existing row
			still has a true SQL NULL for them until explicitly saved once. On Lucee, a null scalar in a HQL
			"SELECT new Map(...)" projection is left out of the resulting java.util.HashMap entirely (not present
			with a null value). On Adobe ColdFusion, projecting a column that is NULL on every returned row throws
			java.lang.NullPointerException: types[i] is null at query execution time (Hibernate can't infer a type
			with no non-null sample) - the COALESCE(..., '') above avoids this on both engines, same as the
			LEFT JOINed fields in getPageCollectionByPageCollectionId() above, just for a plain column instead of a join. --->
			<cfset arrayAppend(result, {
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
			})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getEligiblePageCollectionsForHomepage" access="public" returnType="array" output="false"
			hint="Every visible (2+ member) Page Collection, alphabetical - the set selectable in Configure Homepage, and shown on /collections and the Page Collections pod.">
		<cfset var all = getAllPageCollections()>
		<cfset var result = []>
		<cfset var one = "">
		<cfloop array="#all#" index="one">
			<cfif one.visible>
				<cfset arrayAppend(result, one)>
			</cfif>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPageCollectionsForPost" access="public" returnType="array" output="false"
			hint="Every Page Collection a given Post/Page currently belongs to.">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var Data = "">
		<cfset var result = []>
		<cfquery name="Data" datasource="#application.dsn#">
			SELECT pc.PageCollectionId, pc.Title
			FROM PageCollectionMemberLookup pcm
			INNER JOIN PageCollection pc ON pc.PageCollectionId = pcm.PageCollectionRef
			WHERE pcm.PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
		</cfquery>
		<cfloop query="Data">
			<cfset arrayAppend(result, {pageCollectionId: Data.PageCollectionId, title: Data.Title})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="setPageCollectionsForPost" access="public" returnType="boolean" output="false"
			hint="Saves the multi-select of which Page Collection(s) a Page belongs to, from the Page editor - replaces the post's whole membership list wholesale (unlike addPagesToPageCollection, which is additive-only).">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="pageCollectionIdList" type="string" required="false" default="">
		<cfset var previousCollections = getPageCollectionsForPost(arguments.postId)>
		<cfset var previousCollectionIdList = "">
		<cfset var oneOldCollection = "">
		<cfset var oneOldCollectionId = "">
		<cfset var oneNewCollectionId = "">
		<cfset var maxOrderQuery = "">
		<cfset var maxSortOrder = 0>
		<cfloop array="#previousCollections#" index="oneOldCollection">
			<cfset previousCollectionIdList = listAppend(previousCollectionIdList, oneOldCollection.pageCollectionId)>
		</cfloop>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				DELETE FROM PageCollectionMemberLookup
				WHERE PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
			</cfquery>
			<cfloop list="#arguments.pageCollectionIdList#" index="oneNewCollectionId">
				<cfquery name="maxOrderQuery" datasource="#application.dsn#">
					SELECT MAX(SortOrder) AS MaxSortOrder FROM PageCollectionMemberLookup
					WHERE PageCollectionRef = <cfqueryparam value="#oneNewCollectionId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfset maxSortOrder = isNull(maxOrderQuery.MaxSortOrder) ? -1 : val(maxOrderQuery.MaxSortOrder)>
				<cfquery datasource="#application.dsn#">
					INSERT INTO PageCollectionMemberLookup (Date, PostRef, PageCollectionRef, SortOrder)
					VALUES (
						<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
						<cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">,
						<cfqueryparam value="#oneNewCollectionId#" cfsqltype="cf_sql_integer">,
						<cfqueryparam value="#maxSortOrder + 1#" cfsqltype="cf_sql_integer">
					)
				</cfquery>
			</cfloop>
		</cftransaction>
		<!--- A collection this post just left may have dropped under the 2-page minimum. --->
		<cfloop list="#previousCollectionIdList#" index="oneOldCollectionId">
			<cfif not listFind(arguments.pageCollectionIdList, oneOldCollectionId)>
				<cfset checkAndDissolveIfUnderMinimum(oneOldCollectionId)>
			</cfif>
		</cfloop>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="addPagesToPageCollection" access="public" returnType="boolean" output="false"
			hint="Adds one or more Pages to a Page Collection - additive only, never touches a Page's other Collection memberships, silently skips anything already a member (safe to submit twice).">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="postIdList" type="string" required="false" default="">
		<cfset var onePostId = "">
		<cfset var existingCheck = "">
		<cfset var maxOrderQuery = "">
		<cfset var maxSortOrder = 0>
		<cftransaction>
			<cfloop list="#arguments.postIdList#" index="onePostId">
				<cfquery name="existingCheck" datasource="#application.dsn#">
					SELECT PageCollectionMemberLookupId FROM PageCollectionMemberLookup
					WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
					AND PostRef = <cfqueryparam value="#onePostId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfif existingCheck.recordCount eq 0>
					<cfquery name="maxOrderQuery" datasource="#application.dsn#">
						SELECT MAX(SortOrder) AS MaxSortOrder FROM PageCollectionMemberLookup
						WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
					</cfquery>
					<cfset maxSortOrder = isNull(maxOrderQuery.MaxSortOrder) ? -1 : val(maxOrderQuery.MaxSortOrder)>
					<cfquery datasource="#application.dsn#">
						INSERT INTO PageCollectionMemberLookup (Date, PostRef, PageCollectionRef, SortOrder)
						VALUES (
							<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
							<cfqueryparam value="#onePostId#" cfsqltype="cf_sql_integer">,
							<cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">,
							<cfqueryparam value="#maxSortOrder + 1#" cfsqltype="cf_sql_integer">
						)
					</cfquery>
				</cfif>
			</cfloop>
		</cftransaction>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPageCollectionMembers" access="public" returnType="array" output="false"
			hint="A Page Collection's member Pages, in their stored display order.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var Data = "">
		<cfset var result = []>
		<cfquery name="Data" datasource="#application.dsn#">
			SELECT p.PostId, p.Title
			FROM PageCollectionMemberLookup pcm
			INNER JOIN Post p ON p.PostId = pcm.PostRef
			WHERE pcm.PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
			<!--- SortOrder alone is not a reliable sort when two or more rows share the same value (eg. several
			members added before Save Order was ever used) - without a tie-breaker, the database is free to return
			tied rows in a different order on each run, which looked like the member list reordering itself between
			page loads. PageCollectionMemberLookupId is the insert order, so it keeps ties stable. --->
			ORDER BY pcm.SortOrder ASC, pcm.PageCollectionMemberLookupId ASC
		</cfquery>
		<cfloop query="Data">
			<cfset arrayAppend(result, {postId: Data.PostId, title: Data.Title})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getRelatedPagesByCollection" access="public" returnType="array" output="false"
			hint="Related Pages for a Page editor/single-page view, sourced from Page Collection membership rather than a manually-curated relation like getRelatedPosts(). A Page in more than one Collection gets the combined, deduplicated member list from ALL of them. A Page in no Collection returns an empty array (no fallback). No cap for now - a Collection is a deliberate, curated grouping, not an algorithmic match that could grow unbounded; revisit with a simple LIMIT if a real Collection ever gets unwieldy.">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var collections = getPageCollectionsForPost(arguments.postId)>
		<cfset var result = []>
		<cfset var seenPostIds = {}>
		<cfset var oneCollection = "">
		<cfset var members = "">
		<cfset var oneMember = "">
		<!--- Exclude the page itself from its own related-pages list. --->
		<cfset seenPostIds[arguments.postId] = true>
		<cfloop array="#collections#" index="oneCollection">
			<cfset members = getPageCollectionMembers(oneCollection.pageCollectionId)>
			<cfloop array="#members#" index="oneMember">
				<cfif not structKeyExists(seenPostIds, oneMember.postId)>
					<cfset seenPostIds[oneMember.postId] = true>
					<cfset arrayAppend(result, {PostId: oneMember.postId})>
				</cfif>
			</cfloop>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="savePageCollectionMemberOrder" access="public" returnType="boolean" output="false"
			hint="Saves a new drag-and-drop member order, from Configure Page Collections.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="postIdOrderedList" type="string" required="true">
		<cfset var postId = "">
		<cfset var i = -1>
		<cftransaction>
			<cfloop list="#arguments.postIdOrderedList#" index="postId">
				<cfset i = i + 1>
				<cfquery datasource="#application.dsn#">
					UPDATE PageCollectionMemberLookup
					SET SortOrder = <cfqueryparam value="#i#" cfsqltype="cf_sql_integer">
					WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
					AND PostRef = <cfqueryparam value="#postId#" cfsqltype="cf_sql_integer">
				</cfquery>
			</cfloop>
		</cftransaction>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePageCollectionHeroImage" access="public" returnType="boolean" output="false"
			hint="Updates just the Hero Image field on a Page Collection - used by the generic image-upload editor's pageCollectionHero branch.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="heroImageUrl" type="string" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cftransaction>
			<cfset pc.setHeroImageUrl(arguments.heroImageUrl)>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="savePageCollectionHeroGradient" access="public" returnType="boolean" output="false"
			hint="Updates the Hero Gradient (+ optional overlay text/color) fields on a Page Collection - used by
			gradientEditor.cfm's pageCollection save path. Clears HeroImageUrl so the two plain-string hero options
			(uploaded image vs. picked gradient) can't both be set at once and fight over which one renders - see
			admin/loadPreview.cfm's previewId=2 priority chain. Does not touch EnclosureMedia/Map/Carousel, same as
			savePageCollectionHeroImage above - those still take priority in the render chain if present.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" required="false" default="">
		<cfargument name="heroOverlayTextColor" type="string" required="false" default="">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cftransaction>
			<cfset pc.setHeroGradient(arguments.heroGradient)>
			<cfset pc.setHeroOverlayText(arguments.heroOverlayText)>
			<cfset pc.setHeroOverlayTextColor(arguments.heroOverlayTextColor)>
			<cfset pc.setHeroImageUrl("")>
			<cfset EntitySave(pc)>
		</cftransaction>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPagesForDropdown" access="public" returnType="array" output="false"
			hint="Every Page (IsPage=1, not removed), alphabetical - for the Homepage/Add-Pages pickers.">
		<cfset var Data = []>
		<cfset var result = []>
		<cfset var i = 0>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Post.PostId as PostId,
				Post.Title as Title
			)
			FROM Post as Post
			WHERE Post.IsPage = <cfqueryparam value="1" cfsqltype="cf_sql_bit">
			AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
			AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Post.Title ASC
		</cfquery>
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfset arrayAppend(result, {postId: Data[i]["PostId"], title: Data[i]["Title"]})>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPageCollectionByAlias" access="public" returnType="numeric" output="false"
			hint="Returns the matching visible Page Collection's id for a single-segment URL alias, or 0 if none matches (including one that exists but isn't visible yet).">
		<cfargument name="alias" type="string" required="true">
		<cfset var Data = []>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (PageCollectionId as PageCollectionId)
			FROM PageCollection
			WHERE CollectionAlias = <cfqueryparam value="#arguments.alias#" cfsqltype="cf_sql_varchar" maxlength="100">
			AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfif arrayLen(Data) and isPageCollectionVisible(Data[1]["PageCollectionId"])>
			<cfreturn Data[1]["PageCollectionId"]>
		</cfif>
		<cfreturn 0>
	</cffunction>

	<cffunction name="checkAndDissolveIfUnderMinimum" access="public" returnType="boolean" output="false"
			hint="If a Collection has dropped under its required minimum (2 members normally, 1 for a cross-link Collection - see getPageCollectionRequiredMinimum()), dissolve it: delete the Collection (its own address just stops working, no redirect kept) and queue a one-time admin notice explaining why.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfset var pc = entityLoadByPK("PageCollection", arguments.pageCollectionId)>
		<cfset var memberCount = 0>
		<cfset var requiredMinimum = 2>
		<cfset var members = "">
		<cfset var remainingTitle = "">
		<cfset var message = "">
		<cfset var remainingCollectionIdList = "">
		<cfset var oneRemainingCollectionId = "">
		<cfif not isObject(pc)>
			<cfreturn false>
		</cfif>
		<cfset requiredMinimum = getPageCollectionRequiredMinimum(arguments.pageCollectionId)>
		<cfset memberCount = getPageCollectionMemberCount(arguments.pageCollectionId)>
		<cfif memberCount gte requiredMinimum>
			<cfreturn false>
		</cfif>
		<cfif requiredMinimum eq 2 and memberCount eq 1>
			<!--- The "2 needed, 1 left" case has a natural fallback (the one remaining page) to point the visitor at - not
			true for a cross-link Collection needing just 1, which has no remaining page to redirect to when it dissolves. --->
			<cfset members = getPageCollectionMembers(arguments.pageCollectionId)>
			<cfset remainingTitle = members[1].title>
			<cfset message = "A page collection needs at least two pages. Since '" & pc.getTitle() & "' only had one left, it was removed, and its old address no longer works - visitors go straight to " & remainingTitle & "'s own address now.">
		<cfelseif requiredMinimum eq 1>
			<cfset message = "A cross-link page collection needs at least one page. Since '" & pc.getTitle() & "' had none left, it was removed.">
		<cfelse>
			<cfset message = "A page collection needs at least two pages. Since '" & pc.getTitle() & "' had none left, it was removed.">
		</cfif>
		<!--- If this dissolved Collection was featured on the homepage, drop just this id from the list rather than resetting the whole homepage - Pages and Blog Posts sections (if on) are independent and should keep running. --->
		<cfif application.BlogOptionDbObj.getHomepageShowCollections() and listFindNoCase(application.BlogOptionDbObj.getHomepageCollectionIdList(), arguments.pageCollectionId)>
			<cfloop list="#application.BlogOptionDbObj.getHomepageCollectionIdList()#" index="oneRemainingCollectionId">
				<cfif oneRemainingCollectionId neq arguments.pageCollectionId>
					<cfset remainingCollectionIdList = listAppend(remainingCollectionIdList, oneRemainingCollectionId)>
				</cfif>
			</cfloop>
			<cfset saveHomepageSettings(
				showPages = application.BlogOptionDbObj.getHomepageShowPages(),
				pageIdList = application.BlogOptionDbObj.getHomepagePageIdList(),
				showCollections = len(remainingCollectionIdList) gt 0,
				collectionIdList = remainingCollectionIdList,
				showBlogPosts = application.BlogOptionDbObj.getHomepageShowBlogPosts())>
		</cfif>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				INSERT INTO PageCollectionDissolveNotice (BlogRef, Message, Created, Dismissed)
				VALUES (
					<cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">,
					<cfqueryparam value="#message#" cfsqltype="cf_sql_nvarchar">,
					<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
					0
				)
			</cfquery>
		</cftransaction>
		<cfset deletePageCollection(arguments.pageCollectionId)>
		<cfreturn true>
	</cffunction>

	<cffunction name="getAndDismissPendingDissolveNotices" access="public" returnType="struct" output="false"
			hint="Called once when the admin UI loads. Returns every undismissed dissolve notice, combined into a single message (per the 'only pop up once, batched not stacked' decision), and marks them dismissed so they never show again.">
		<cfset var q = "">
		<cfset var messages = []>
		<cfset var combined = "">
		<cfquery name="q" datasource="#application.dsn#">
			SELECT PageCollectionDissolveNoticeId, Message
			FROM PageCollectionDissolveNotice
			WHERE BlogRef = <cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">
			AND Dismissed = 0
			ORDER BY Created
		</cfquery>
		<!--- Built with explicit lowercase bracket keys, not {hasNotice:...} struct-literal syntax - Lucee uppercases bare struct-literal keys (HASNOTICE/MESSAGE) when serializing to JSON for the AJAX caller in configurePageCollections.cfm, which reads response.hasNotice/response.message with case-sensitive JS property access. --->
		<cfif q.recordCount eq 0>
			<cfset var emptyResult = {}>
			<cfset emptyResult["hasNotice"] = false>
			<cfset emptyResult["message"] = "">
			<cfreturn emptyResult>
		</cfif>
		<cfloop query="q">
			<cfset arrayAppend(messages, Message)>
		</cfloop>
		<cfset combined = arrayToList(messages, chr(10) & chr(10))>
		<cfquery datasource="#application.dsn#">
			UPDATE PageCollectionDissolveNotice
			SET Dismissed = 1
			WHERE BlogRef = <cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">
			AND Dismissed = 0
		</cfquery>
		<cfset var result = {}>
		<cfset result["hasNotice"] = true>
		<cfset result["message"] = combined>
		<cfreturn result>
	</cffunction>

	<cffunction name="getHomepageSettings" access="public" returnType="struct" output="false"
			hint="For Configure Homepage: the current additive section toggles/lists, plus a plain-language description of what's live right now.">
		<!--- A blog from before 4.8 has nothing saved here until Configure Homepage is used (2026-12-02): that is the latest posts, as on a new blog. --->
		<cfset var showPages = application.BlogOptionDbObj.getHomepageShowPages()>
		<cfif isNull(showPages)><cfset showPages = false></cfif>
		<cfset var pageIdList = application.BlogOptionDbObj.getHomepagePageIdList()>
		<cfif isNull(pageIdList)><cfset pageIdList = ""></cfif>
		<cfset var showCollections = application.BlogOptionDbObj.getHomepageShowCollections()>
		<cfif isNull(showCollections)><cfset showCollections = false></cfif>
		<cfset var collectionIdList = application.BlogOptionDbObj.getHomepageCollectionIdList()>
		<cfif isNull(collectionIdList)><cfset collectionIdList = ""></cfif>
		<cfset var showBlogPosts = application.BlogOptionDbObj.getHomepageShowBlogPosts()>
		<cfif isNull(showBlogPosts)><cfset showBlogPosts = true></cfif>
		<cfset var post = "">
		<cfset var pc = "">
		<cfset var previewAbout = []>
		<!--- Site Wizard's preview (2026-10-20): a signed-in owner's ?previewHome=posts|featured|about shows that layout without saving it. --->
		<cfif isDefined("url.previewHome") and isSimpleValue(url.previewHome) and listFind("posts,featured,about", url.previewHome) and application.Udf.isLoggedIn()>
			<cfset previewAbout = ormExecuteQuery("SELECT PostId FROM Post WHERE Title = 'About' AND IsPage = :isPage AND Remove = :removed ORDER BY PostId", { isPage = true, removed = false })>
			<cfset showCollections = false>
			<cfset collectionIdList = "">
			<cfif url.previewHome eq "posts" or not arrayLen(previewAbout)>
				<cfset showPages = false><cfset pageIdList = ""><cfset showBlogPosts = true>
			<cfelse>
				<cfset showPages = true><cfset pageIdList = previewAbout[1]><cfset showBlogPosts = url.previewHome eq "featured">
			</cfif>
		</cfif>
		<cfset var oneId = "">
		<cfset var pageTitles = "">
		<cfset var collectionTitles = "">
		<cfset var textParts = []>
		<!--- The single-page override: if this is the ONLY thing enabled and there's exactly one Page, that Page IS the
		homepage (index.cfm handles the actual override - this just describes it in plain language too). --->
		<cfif showPages and listLen(pageIdList) eq 1>
			<cfset post = entityLoadByPK("Post", pageIdList)>
			<cfreturn { showPages: showPages, pageIdList: pageIdList, showCollections: showCollections, collectionIdList: collectionIdList, showBlogPosts: showBlogPosts, currentText: isObject(post) ? "the page '" & post.getTitle() & "'" : "the latest posts" }>
		</cfif>
		<cfif showPages and listLen(pageIdList) gt 1>
			<cfloop list="#pageIdList#" index="oneId">
				<cfset post = entityLoadByPK("Post", oneId)>
				<cfif isObject(post)>
					<cfset pageTitles = listAppend(pageTitles, "'" & post.getTitle() & "'")>
				</cfif>
			</cfloop>
			<cfif len(pageTitles)>
				<cfset arrayAppend(textParts, listLen(pageIdList) & " featured pages (" & pageTitles & ")")>
			</cfif>
		</cfif>
		<cfif showCollections and len(collectionIdList)>
			<cfloop list="#collectionIdList#" index="oneId">
				<cfset pc = entityLoadByPK("PageCollection", oneId)>
				<cfif isObject(pc) and isPageCollectionVisible(oneId)>
					<cfset collectionTitles = listAppend(collectionTitles, "'" & pc.getTitle() & "'")>
				</cfif>
			</cfloop>
			<cfif len(collectionTitles)>
				<cfset arrayAppend(textParts, listLen(collectionIdList) & " featured collections (" & collectionTitles & ")")>
			</cfif>
		</cfif>
		<cfif showBlogPosts>
			<cfset arrayAppend(textParts, "the latest blog posts")>
		</cfif>
		<cfreturn { showPages: showPages, pageIdList: pageIdList, showCollections: showCollections, collectionIdList: collectionIdList, showBlogPosts: showBlogPosts, currentText: arrayLen(textParts) ? arrayToList(textParts, ", then ") : "the latest posts" }>
	</cffunction>

	<cffunction name="getFrontPageStatus" access="public" returnType="struct" output="false"
			hint="After a post or page is released (2026-10-21, owner): whether it shows on the homepage, in a sentence for the post editor. Empty when it isn't live yet (not released, removed, or scheduled for later).">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var post = entityLoadByPK("Post", arguments.postId)>
		<cfset var settings = "">
		<cfset var noun = "">
		<cfset var anySection = false>
		<cfset var collection = "">
		<cfset var summary = "">
		<cfset var summaryParts = []>
		<cfif not isObject(post) or not post.getReleased() or post.getRemove()>
			<cfreturn {}>
		</cfif>
		<cfif not isNull(post.getDatePosted()) and isDate(post.getDatePosted()) and post.getDatePosted() gt variables.blog.blogNow()>
			<cfreturn {}>
		</cfif>
		<cfset settings = getHomepageSettings()>
		<cfset noun = post.getIsPage() ? "page" : "post">
		<cfset anySection = settings.showPages or settings.showCollections or settings.showBlogPosts>
		<cfif post.getIsPage()>
			<cfif settings.showPages and listFind(settings.pageIdList, arguments.postId)>
				<cfif listLen(settings.pageIdList) eq 1 and not settings.showBlogPosts and not settings.showCollections>
					<cfreturn { "onFrontPage": "yes", "message": "Your page is live, and it's your homepage." }>
				</cfif>
				<cfreturn { "onFrontPage": "yes", "message": "Your page is live, and it's featured on your homepage." }>
			</cfif>
			<cfif settings.showCollections>
				<cfloop array="#getPageCollectionsForPost(arguments.postId)#" index="collection">
					<cfif listFind(settings.collectionIdList, collection.pageCollectionId)>
						<cfreturn { "onFrontPage": "yes", "message": "Your page is live, and it's on your homepage in the '" & collection.title & "' collection." }>
					</cfif>
				</cfloop>
			</cfif>
		<cfelseif not anySection or settings.showBlogPosts>
			<!--- Nothing chosen is the plain blog listing, which shows the newest posts too. --->
			<cfreturn { "onFrontPage": "yes", "message": "Your post is live, and it's on your homepage with your latest posts." }>
		</cfif>
		<!--- What the homepage shows, in counts like Configure Homepage's own summary (the titles of every featured collection made it too long). --->
		<cfif settings.showPages and listLen(settings.pageIdList) eq 1>
			<cfset summary = settings.currentText>
		<cfelse>
			<cfif settings.showPages and listLen(settings.pageIdList)>
				<cfset arrayAppend(summaryParts, listLen(settings.pageIdList) & " featured pages")>
			</cfif>
			<cfif settings.showCollections and listLen(settings.collectionIdList)>
				<cfset arrayAppend(summaryParts, listLen(settings.collectionIdList) & " featured " & (listLen(settings.collectionIdList) eq 1 ? "collection" : "collections"))>
			</cfif>
			<cfif settings.showBlogPosts>
				<cfset arrayAppend(summaryParts, "the latest blog posts")>
			</cfif>
			<cfset summary = arrayToList(summaryParts, ", then ")>
		</cfif>
		<!--- Say what Yes does (2026-11-11, owner 11-08: Yes opened Configure Homepage and nothing said where the page goes). "open" is what
		Configure Homepage starts with: the page picked under Featured Pages, or Blog Posts checked. --->
		<cfif post.getIsPage()>
			<cfreturn { "onFrontPage": "no", "open": arguments.postId, "message": "Your page is live, but it isn't on your homepage, which shows " & summary & ". Yes opens Configure Homepage with your page picked under Featured Pages; click Save there to add it. Add it to your homepage?" }>
		</cfif>
		<cfreturn { "onFrontPage": "no", "open": "blogPosts", "message": "Your post is live, but it isn't on your homepage, which shows " & summary & ". Yes opens Configure Homepage with Blog Posts checked; click Save there to show your latest posts. Show them on your homepage?" }>
	</cffunction>

	<cffunction name="saveHomepageSettings" access="public" returnType="boolean" output="false"
			hint="Saves the Configure Homepage picker - three independently toggled, additive sections. Every Page Collection selected must already have 2+ members - it must already be visible to be selectable here.">
		<cfargument name="showPages" type="boolean" required="false" default="false">
		<cfargument name="pageIdList" type="string" required="false" default="" hint="Comma separated, ORDERED list of PostIds. Ignored (saved empty) when showPages is false.">
		<cfargument name="showCollections" type="boolean" required="false" default="false">
		<cfargument name="collectionIdList" type="string" required="false" default="" hint="Comma separated, ORDERED list of PageCollectionIds. Ignored (saved empty) when showCollections is false.">
		<cfargument name="showBlogPosts" type="boolean" required="false" default="false">
		<cfset var safePageIdList = arguments.showPages ? arguments.pageIdList : "">
		<cfset var safeCollectionIdList = arguments.showCollections ? arguments.collectionIdList : "">
		<cfset var oneCollectionId = "">
		<cfif arguments.showPages and not len(safePageIdList)>
			<!--- The picker asked to show Pages but sent nothing to show - refuse rather than silently turning the toggle into a no-op the admin wouldn't understand. --->
			<cfreturn false>
		</cfif>
		<cfif arguments.showCollections>
			<cfif not len(safeCollectionIdList)>
				<cfreturn false>
			</cfif>
			<!--- Refuse the whole save if ANY selected Collection isn't visible yet (fewer than 2 members) - rather than silently dropping it, since that's not what the admin asked for. --->
			<cfloop list="#safeCollectionIdList#" index="oneCollectionId">
				<cfif not isPageCollectionVisible(oneCollectionId)>
					<cfreturn false>
				</cfif>
			</cfloop>
		</cfif>
		<!--- Update via the entity's own setters + EntitySave on a freshly-loaded instance, not the long-lived application.BlogOptionDbObj directly and not raw SQL - see checkAndDissolveIfUnderMinimum's own notes on why (stale in-request reads with raw SQL, NonUniqueObjectException with the shared instance directly). --->
		<cftransaction>
			<cfset var freshBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
			<cfset freshBlogOption.setHomepageShowPages(arguments.showPages)>
			<cfset freshBlogOption.setHomepagePageIdList(safePageIdList)>
			<cfset freshBlogOption.setHomepageShowCollections(arguments.showCollections)>
			<cfset freshBlogOption.setHomepageCollectionIdList(safeCollectionIdList)>
			<cfset freshBlogOption.setHomepageShowBlogPosts(arguments.showBlogPosts)>
			<cfset EntitySave(freshBlogOption)>
		</cftransaction>
		<!--- Now that the save has committed, refresh the shared application-scoped copy so other code reading it in this same request (or before the next reinit) sees the new value. --->
		<cfset application.BlogOptionDbObj = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId())>
		<!--- Configure Homepage's toggles/picks drive curatedHomepageContentHtml.cfm's Featured Pages/Collections
		sections, the Blog Posts row budget (so the "All Blogs" cache too), and pageCollectionListContentHtml.cfm's
		curated branch - flush them all now rather than waiting for their 24h timeout. --->
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn true>
	</cffunction>

	<cffunction name="getPageCollectionsForGrid" access="public" returnType="array" output="false"
			hint="Grid-shaped version of getAllPageCollections() - PascalCase Map fields (matching every other *ForGrid function's output shape, e.g. getPostsForGrid/getCategoriesForGrid) plus a computed Status column, for Configure Page Collections' Kendo/jsGrid pair.">
		<cfset var Data = []>
		<cfset var result = []>
		<cfset var i = 0>
		<cfset var oneMemberCount = 0>
		<cfset var oneRequiredMinimum = 2>
		<cfset var oneNeeded = 0>
		<cfset var oneRow = {}>
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				PageCollectionId as PageCollectionId,
				Title as Title,
				Description as Description,
				HeroImageUrl as HeroImageUrl,
				ExternalUrl as ExternalUrl,
				Created as Created
			)
			FROM PageCollection
			WHERE BlogRef = #application.BlogDbObj.getBlogId()#
			ORDER BY Title ASC
		</cfquery>
		<!--- Explicit bracket-notation keys, not {PascalCase: ...} struct-literal syntax - Lucee uppercases bare
		struct-literal keys when serializing to JSON, which breaks the grids' case-sensitive JS field access
		(same lesson as getAndDismissPendingDissolveNotices/getHomepageSettings, confirmed the hard way here via
		a live grid showing "undefined" in every cell until this was fixed). --->
		<cfloop from="1" to="#arrayLen(Data)#" index="i">
			<cfset oneMemberCount = getPageCollectionMemberCount(Data[i]["PageCollectionId"])>
			<cfset oneRequiredMinimum = len(Data[i]["ExternalUrl"]) ? 1 : 2>
			<cfset oneNeeded = oneRequiredMinimum - oneMemberCount>
			<cfset oneRow = {}>
			<cfset oneRow["PageCollectionId"] = Data[i]["PageCollectionId"]>
			<cfset oneRow["Title"] = Data[i]["Title"]>
			<cfset oneRow["Description"] = Data[i]["Description"]>
			<cfset oneRow["HeroImageUrl"] = Data[i]["HeroImageUrl"]>
			<cfset oneRow["ExternalUrl"] = Data[i]["ExternalUrl"]>
			<cfset oneRow["MemberCount"] = oneMemberCount>
			<cfset oneRow["Status"] = (oneMemberCount gte oneRequiredMinimum) ? "Live" : "Needs " & oneNeeded & " more page" & (oneNeeded neq 1 ? "s" : "")>
			<cfset oneRow["Created"] = Data[i]["Created"]>
			<cfset arrayAppend(result, oneRow)>
		</cfloop>
		<cfreturn result>
	</cffunction>

	<cffunction name="getPageCollectionByPageCollectionId" access="public" returntype="array" output="false"
			hint="Same shape/field names as getPostByPostId's enclosure-related fields (MediaId, MediaUrl, MediaPath,
			MediaType, MimeType, EnclosureMapId, EnclosureCarouselId, ProviderVideoId, MediaVideoCoverUrl,
			MediaVideoVttFileUrl), so enclosureImageEditor.cfm and azureMap.cfm can read either a Post or a Page
			Collection through the exact same getPost[1][...] code without branching on every field access.">
		<cfargument name="pageCollectionId" type="numeric" required="true">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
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
				MediaType.MediaType as MediaType,
				MimeType.MimeTypeId as MimeTypeId,
				MimeType.MimeType as MimeType
			)
			FROM PageCollection as pc
			LEFT JOIN pc.EnclosureMedia as Enclosure
			LEFT JOIN Enclosure.MediaTypeRef as MediaType
			LEFT JOIN Enclosure.MimeTypeRef as MimeType
			LEFT JOIN pc.EnclosureMap as EnclosureMap
			LEFT JOIN pc.EnclosureCarousel as EnclosureCarousel
			WHERE pc.PageCollectionId = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
		</cfquery>

		<!--- Every LEFT JOINed column above is a true SQL/Java null when this Page Collection has no
		Enclosure/Map/Carousel row yet (the common case - a fresh collection). Adobe ColdFusion's
		<cfset x = nullValue> does not create the variable "x" at all (unlike Lucee), so a caller doing
		<cfset mediaUrl = getPost[1]["MediaUrl"]> on an untouched raw null throws "Variable MEDIAURL is undefined"
		the moment it's read - normalize every field to '' here (empty string reads as "no value" everywhere this
		result is consumed, e.g. len(enclosureMapId), matching Post's own convention) so this is a true drop-in
		replacement for getPostByPostId's enclosure fields regardless of engine. --->
		<cfset var normalizedFields = ["MediaId","MediaTitle","MediaPath","MediaUrl","MediaThumbnailUrl","MediaHeight","MediaSize","MediaVideoCoverUrl","MediaVideoVttFileUrl","ProviderVideoId","EnclosureMapId","EnclosureCarouselId","MediaType","MimeTypeId","MimeType"]>
		<cfif arrayLen(Data)>
			<cfloop array="#normalizedFields#" index="fieldName">
				<cfif not structKeyExists(Data[1], fieldName) or isNull(Data[1][fieldName])>
					<cfset Data[1][fieldName] = "">
				</cfif>
			</cfloop>
		</cfif>

		<cfreturn Data>

	</cffunction>


	<cffunction name="removePageFromPageCollection" access="public" returnType="struct" output="false"
			hint="Takes one Page out of one Page Collection, from the Remove button on the Page Collection Detail window. The Page itself and its other Collection memberships are not touched. If that leaves the Collection under its required minimum (see getPageCollectionRequiredMinimum()), it is dissolved the same way setPageCollectionsForPost does it, and the notice that queues is returned here and marked shown, since the admin is looking at the window right now.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var result = {}>
		<cfset var notice = "">
		<cfset result["removed"] = false>
		<cfset result["dissolved"] = false>
		<cfset result["message"] = "">
		<cfif not isObject(entityLoadByPK("PageCollection", arguments.pageCollectionId))>
			<cfreturn result>
		</cfif>
		<cftransaction>
			<cfquery datasource="#application.dsn#">
				DELETE FROM PageCollectionMemberLookup
				WHERE PageCollectionRef = <cfqueryparam value="#arguments.pageCollectionId#" cfsqltype="cf_sql_integer">
				AND PostRef = <cfqueryparam value="#arguments.postId#" cfsqltype="cf_sql_integer">
			</cfquery>
		</cftransaction>
		<cfset result["removed"] = true>
		<cfif checkAndDissolveIfUnderMinimum(arguments.pageCollectionId)>
			<cfset result["dissolved"] = true>
			<cfset notice = getAndDismissPendingDissolveNotices()>
			<cfset result["message"] = notice["message"]>
		</cfif>
		<cfset variables.blog.flushGalaxieCache('pageCollection')>
		<cfreturn result>
	</cffunction>

	<cffunction name="fixPageCollectionAliasClashes" access="public" returnType="array" output="false"
			hint="Gives a new alias to every Page Collection that shares its alias with a page that isn't removed, or with an older collection, and tells the admin once (the same one-time notice a dissolved collection uses). The page keeps its address, which is the one that worked. Returns what changed: an array of {title, oldAlias, newAlias}. Run once at each application start.">
		<cfset var changes = []>
		<cfset var collections = ormExecuteQuery("FROM PageCollection WHERE BlogRef = #application.BlogDbObj.getBlogId()# ORDER BY PageCollectionId ASC")>
		<cfset var pc = "">
		<cfset var oldAlias = "">
		<cfset var newAlias = "">
		<cfset var seenAliases = {}>
		<cfset var change = "">
		<cfset var message = "">
		<cfset var sharedWith = "">
		<cfloop array="#collections#" index="pc">
			<cfset oldAlias = isNull(pc.getCollectionAlias()) ? "" : pc.getCollectionAlias()>
			<cfif len(oldAlias) and (structKeyExists(seenAliases, oldAlias) or variables.blog.isAliasUsedByPage(oldAlias))>
				<cfset sharedWith = structKeyExists(seenAliases, oldAlias) ? "collection" : "page">
				<cfset newAlias = variables.blog.makeUniqueAlias(oldAlias, "collection", pc.getPageCollectionId())>
				<cftransaction>
					<cfset pc.setCollectionAlias(newAlias)>
					<cfset EntitySave(pc)>
				</cftransaction>
				<cfset change = {}>
				<cfset change["title"] = pc.getTitle()>
				<cfset change["oldAlias"] = oldAlias>
				<cfset change["newAlias"] = newAlias>
				<cfset change["sharedWith"] = sharedWith>
				<cfset arrayAppend(changes, change)>
				<cfset seenAliases[newAlias] = true>
			<cfelseif len(oldAlias)>
				<cfset seenAliases[oldAlias] = true>
			</cfif>
		</cfloop>
		<cfif arrayLen(changes)>
			<cfloop array="#changes#" index="change">
				<cfif change["sharedWith"] eq "page">
					<cfset message = "The page collection '" & change["title"] & "' had the same address as a page (/" & change["oldAlias"] & "), so its link opened the page instead. Its address is now /" & change["newAlias"] & ". The page keeps its own address.">
				<cfelse>
					<cfset message = "The page collection '" & change["title"] & "' had the same address as an older page collection (/" & change["oldAlias"] & "), so its link opened the other one. Its address is now /" & change["newAlias"] & ".">
				</cfif>
				<cflog file="galaxieBlog" type="information" text="Page collection alias changed: #change['oldAlias']# -> #change['newAlias']#">
				<cftransaction>
					<cfquery datasource="#application.dsn#">
						INSERT INTO PageCollectionDissolveNotice (BlogRef, Message, Created, Dismissed)
						VALUES (
							<cfqueryparam value="#application.BlogDbObj.getBlogId()#" cfsqltype="cf_sql_integer">,
							<cfqueryparam value="#message#" cfsqltype="cf_sql_nvarchar">,
							<cfqueryparam value="#now()#" cfsqltype="cf_sql_timestamp">,
							0
						)
					</cfquery>
				</cftransaction>
			</cfloop>
			<cfset variables.collectionAliasCache = structNew()>
			<cfset variables.blog.flushGalaxieCache('all')>
		</cfif>
		<cfreturn changes>
	</cffunction>

</cfcomponent>
