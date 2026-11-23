<cfcomponent displayName="Categories" extends="GalaxieService" output="true" hint="Categories and which posts are in them. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.categories.">

			
	<!--- //************************************************************************************************************
			Categories
	//**************************************************************************************************************--->

	<cffunction name="getCategory" access="public" returnType="array" output="false" 
			hint="Returns an array containing the category name and alias for a specific blog entry. This is used in coreLogic.cfm, blogContentHtml.cfm, adminInterface.cfm, parsesses.cfm and xmlpc.cfm along with other places.">
		<!--- All of the types are strings as empty strings are passed in --->
		<cfargument name="categoryId" type="string" default="" required="false">
		<cfargument name="parentCategoryId" type="string" default="" required="false">
		<cfargument name="categoryUuid" type="string" default="" required="false">
		<cfargument name="category" type="string" default="" required="false">
		<cfargument name="categoryAlias" type="string" default="" required="false">
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategorySubLevel as CategorySubLevel,
				Category.Category as Category, 
				Category.Category as CategoryDesc, 
				Category.CategoryAlias as CategoryAlias,
				Category.CategoryUuid as CategoryUuid
			)
			FROM Category as Category
			WHERE 0=0
			<cfif len(arguments.categoryId)>
				AND CategoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.categoryUuid)>
				AND CategoryUuid = <cfqueryparam value="#arguments.categoryUuid#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
			<cfif len(arguments.category)>
				AND Category.Category = <cfqueryparam value="#arguments.category#" cfsqltype="cf_sql_varchar" maxlength="125">
			</cfif>
			<cfif len(arguments.categoryAlias)>
				AND CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
			<cfif len(arguments.parentCategoryId)>
				AND ParentCategoryRef = <cfqueryparam value="#arguments.parentCategoryId#" cfsqltype="cf_sql_integer">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCategories" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the categories as well as their count for a specified blog. This is uses in the search.cfm, searchResults.cfm, ProxyController.cfc, adminInterface.cfm and blogContentHtml.cfm templates">
		
		<cfargument name="parentCategory" type="boolean" default="false" required="false">
		<cfargument name="childCategory" type="boolean" default="false" required="false">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var categoryId = "">
		<cfset var getAllCategoryPostCounts = "">
		<cfset var i = "">
		<cfset var postCount = "">
		<cfset var postCountByCategoryId = "">
		
		<cfset var getCategories = []>
		<cfset var getTotal = "">

		<cfquery name="getCategories" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategoryUuid as CategoryUuid,
				Category.Category as Category,
				Category.CategoryAlias as CategoryAlias,
				'' as PostCount
			)
			FROM  
				Category as Category
			WHERE 
				0=0
			<cfif arguments.parentCategory>
				AND ParentCategoryRef = 0
			</cfif>
			<cfif arguments.childCategory>
				AND ParentCategoryRef > 0 
			</cfif>
				AND Category.BlogRef = #application.BlogDbObj.getBlogId()#	
			ORDER BY Category.Category
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every category in a single query instead of running one query per category in a loop. Originally this ran a separate HQL query per category (an N+1 pattern) from within a loop - since this function is called on essentially every page view (via topMenuHtml.cfm), that meant many small queries per request hammering the Post/PostCategoryLookup/Category tables, which showed up in production as SQL Server deadlocks (org.hibernate.exception.LockAcquisitionException) under concurrent traffic. Getting every count in one round trip removes that contention. --->
		<cfif arrayLen(getCategories)>

			<cfquery name="getAllCategoryPostCounts" dbtype="hql">
				SELECT new Map (
					Category.CategoryId as CategoryId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
					AND Category.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Category.CategoryId
			</cfquery>

			<!--- Build a CategoryId -> PostCount lookup so every category can be populated in a single pass. --->
			<cfset postCountByCategoryId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllCategoryPostCounts)#" index="i">
				<cfset postCountByCategoryId[getAllCategoryPostCounts[i]["CategoryId"]] = getAllCategoryPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getCategories)#" index="i">

				<cfset categoryId = getCategories[i]["CategoryId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByCategoryId, categoryId) and isNumeric(postCountByCategoryId[categoryId])>
					<cfset postCount = postCountByCategoryId[categoryId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>

				<!--- Modify the array values and add the post count --->
				<cfset getCategories[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getCategories)>--->

		<cfreturn getCategories>
		
	</cffunction>
			
	<cffunction name="getCategoriesForGrid" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the categories as well as their count for a specified blog. This is used in ProxyController.cfc and the categories grid">
		<cfargument name="category" type="string" required="false" default="">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="date" type="string" required="false" default="">
			
		<cfset var getCategories = []>
		<cfset var getTotal = "">

		<!--- Note: caching may no longer be necessary here as the new ORM logic should fix some of the performance issues of the original ad-hoc BlogCfc query. --->
		<cfif structKeyExists(variables, "categoryCache") and arguments.usecache>
			<cfreturn variables.categoryCache>
		</cfif>

		<cfquery name="getCategories" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.CategoryUuid as CategoryUuid,
				Category.Category as Category,
				Category.CategoryAlias as CategoryAlias,
				'' as PostCount,
				Category.Date as Date
			)
			FROM  
				Category as Category
			WHERE 
				0=0
			<cfif arguments.category neq ''>
				AND Category.Category LIKE <cfqueryparam value="%#arguments.category#%">
			</cfif>
			<cfif arguments.alias neq ''>
				AND Category.CategoryAlias LIKE <cfqueryparam value="%#arguments.alias#%">
			</cfif>
			<cfif arguments.date neq ''>
				AND Category.Date LIKE <cfqueryparam value="%#arguments.date#%">
			</cfif>
				AND Category.BlogRef = #application.BlogDbObj.getBlogId()#	
				ORDER BY Category.Category
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every category in a single query instead of running one query per category in a loop (see getCategories() above, which had the identical N+1 pattern and was fixed for the same reason - production SQL Server deadlocks under concurrent traffic). This grid is admin-only/lower-traffic than getCategories(), but it's the same defect so it's fixed the same way. --->
		<cfif arrayLen(getCategories)>

			<cfquery name="getAllCategoryPostCounts" dbtype="hql">
				SELECT new Map (
					Category.CategoryId as CategoryId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
					AND Category.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Category.CategoryId
			</cfquery>

			<!--- Build a CategoryId -> PostCount lookup so every category can be populated in a single pass. --->
			<cfset postCountByCategoryId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllCategoryPostCounts)#" index="i">
				<cfset postCountByCategoryId[getAllCategoryPostCounts[i]["CategoryId"]] = getAllCategoryPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getCategories)#" index="i">

				<cfset categoryId = getCategories[i]["CategoryId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByCategoryId, categoryId)>
					<cfset postCount = postCountByCategoryId[categoryId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>
				<!--- postCount: <cfoutput>#postCount#</cfoutput> --->

				<!--- Modify the array values and add the post count --->
				<cfset getCategories[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getCategories)>--->

		<cfreturn getCategories>
		
	</cffunction>

	<cffunction name="getCategoriesForPost" access="public" returnType="array" output="false" 
			hint="Returns a array containing all of the categories for a specific blog entry. Used in the adminInterface.cfm template">
		<cfargument name="postId" type="numeric" required="true">
			
		<cfset var Data = "[]">

		<cfif not variables.blog.posts.postExists(arguments.postId) and !isNumeric(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postId#' does not exist.")>
		</cfif>

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategoryUuid as CategoryUuid, 
				Category.Category as Category
			)
			FROM 
				PostCategoryLookup as PostCategoryLookup,
				Category as Category
			WHERE 
				PostCategoryLookup.CategoryRef = Category.CategoryId
				AND PostCategoryLookup.PostRef = #arguments.postId#		
		</cfquery>

		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getCategoriesByPostId" access="public" returntype="array" output="false"
		hint="Returns the categories for a given post id. Used in the blogContentHtml.cfm and Blog.cfc templates">	
		<cfargument name="postId" type="numeric" required="true">
			
		<cfset var Data = "[]">
			
		<cfif isNumeric(postId)>
			<!--- Get the categories. --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map (
					Category.CategoryId as CategoryId,
					Category.ParentCategoryRef as ParentCategoryRef,
					Category.CategorySubLevel as CategorySubLevel,
					Category.CategoryUuid as CategoryUuid, 
					Category.Category as Category
				)
				FROM 
					PostCategoryLookup as PostCategoryLookup,
					Category as Category
				WHERE 
					PostCategoryLookup.CategoryRef = Category.CategoryId
					<!--- Pass in the PostId --->
					AND PostCategoryLookup.PostRef = #arguments.postId#
			</cfquery>
		</cfif><!---<cfif isNumeric(postId)>--->
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getCategoryIdByCategoryAlias" access="public" returnType="string" output="false" 
			hint="Returns the categoryId, if it exists, using the category alias. This is used on the RSS feed when an alias is used in the catId URL">
		<cfargument name="categoryAlias" type="string" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId
			)
			FROM Category as Category
			WHERE 0=0
				AND CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		<cfif arrayLen(Data)>
			<cfreturn Data[1]["CategoryId"]>
		<cfelse>
			<cfreturn 0>
		</cfif>

	</cffunction>

	<cffunction name="getCategoryList" access="public" returnType="string" output="false"
			hint="Returns a list of category id's or names depending upon the listType argument.">
		<cfargument name="listType" type="string" required="true" hint="Either categoryList, categoryIdList, or categoryAliasList. This is  used in the add category admin UI">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.Category as Category, 
				Category.CategoryDesc as CategoryDesc, 
				Category.CategoryAlias as CategoryAlias
				
			)
			FROM Category
			WHERE 
				BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arguments.listType eq 'categoryIdList'>
			<cfparam name="local.categoryIdList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset categoryIdList = categoryIdList & Data[i]["CategoryId"] & ",">
					<cfelse>
						<cfset categoryIdList = categoryIdList & Data[i]["CategoryId"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn categoryIdList>
				
		<cfelseif listType eq 'categoryList'>
			<cfparam name="local.categoryList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset categoryList = categoryList & Data[i]["Category"] & ",">
					<cfelse>
						<cfset categoryList = categoryList & Data[i]["Category"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of categories --->
			<cfreturn categoryList>
				
		<cfelseif arguments.listType eq 'categoryAliasList'>
			<cfparam name="local.categoryAliasList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset categoryAliasList = categoryAliasList & Data[i]["CategoryAlias"] & ",">
					<cfelse>
						<cfset categoryAliasList = categoryAliasList & Data[i]["CategoryAlias"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn categoryAliasList>
		</cfif>
						
	</cffunction>
			
	<cffunction name="getParentCategoryQuery" 
			hint="Finds and returns a query object of the parent categories to generate breadcrumb navigation.">
		<cfargument name="categoryId" required="true" hint="Pass in the initial cateoryId to start things off">
		<!--- Note: this argument is *not* used externally but called within this function recursively --->
		<cfargument name="parentCategoriesQuery" required="false" default="" hint="this is the final list that will be returned when there are no more parentCategoryId's left">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var category = "">
		<cfset var categoryLevel = "">
		<cfset var categoryList = "">
		<cfset var getCategory = "">
		<cfset var parentCategoryId = "">

		<!---
		Example usage:
		<cfset categoryList = getParentCategoryQuery(56,'')> 
		<cfdump var="#categoryList#">
		--->
			
		<!--- Set the parentCategoriesQuery variable --->
		<cfset parentCategoriesQuery = arguments.parentCategoriesQuery>

		<!--- Get the current category (this is a HQL array) --->
		<cfset getCategory = application.blog.categories.getCategory(categoryId=arguments.categoryId)>
		
		<!--- Extract the data --->
		<cfif arrayLen(getCategory)>
		
			<cfset parentCategoryId = getCategory[1]["ParentCategoryRef"]>
			<cfset categoryId = getCategory[1]["CategoryId"]>
			<cfset category = getCategory[1]["Category"]>
			<cfset categoryLevel = getCategory[1]["CategorySubLevel"]>

			<!--- Create a new three-column query, specifying the column data types. Note: don't use len() here to test for existence as its a copmlex object ---> 
			<cfif not isQuery(parentCategoriesQuery)>
				<cfset parentCategoriesQuery = queryNew("CategoryId, ParentCategoryId, Category, CategoryLink, CategoryLevel", "integer, integer, varchar, varchar, integer")> 
				<!--- Create new rows in the query. We need as many rows as we have category levels ---> 
				<cfset queryAddRow(parentCategoriesQuery, categoryLevel)>
			</cfif><!---<cfif not isQuery(parentCategoriesQuery)>--->

			<!--- Fallback condition --->
			<cfif parentCategoriesQuery.recordcount gte 7>

				<!---There should never be more than 7 rows in this query. Send the data back as is.--->
				<cfreturn parentCategoriesQuery>

			<cfelse><!---<cfif parentCategoriesQuery.recordcount gte 7>--->
				<!--- Set the values of the cells in the query ---> 
				<cfset querySetCell(parentCategoriesQuery, "CategoryId", categoryId, categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "ParentCategoryId", parentCategoryId, categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "Category", category, categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "CategoryLink", application.blog.makeCategoryLink(categoryId), categoryLevel)> 
				<cfset querySetCell(parentCategoriesQuery, "CategoryLevel", categoryLevel, categoryLevel)> 

				<!--- If there is a parentCategoryId, call this function recursively and pass in the new parentCategoryId. Otherwise, return the categoryIdList. Note: we must use a cfreturn to call the function recursively, otherwise the categoryIdList will not be returned properly. --->
				<cfif parentCategoryId>
					<cfreturn getParentCategoryQuery(parentCategoryId,parentCategoriesQuery)>			
				<cfelse>
					<cfreturn parentCategoriesQuery>
				</cfif>

			</cfif><!---<cfif parentCategoriesQuery.recordcount gte 7>--->
						
		<cfelse><!---<cfif arrayLen(getCategory)>--->
			<!--- Return the empty parentCategoriesQuery --->
			<cfreturn parentCategoriesQuery>		
		</cfif><!---<cfif arrayLen(getCategory)>--->

	</cffunction>
	
	<cffunction name="getPageCategories" access="public" returntype="array" output="false"
			hint="Gets all of the categories used by pages.">
		<cfargument name="pageCategoryType" type="string" required="false" default="all" hint="Determines if we should only get the 'parent', 'child' or 'all' of the page categories.">
		<cfargument name="released" type="boolean" required="false" default="true" hint="Only get released categories?">
		<cfargument name="postId" type="string" required="false" default="" hint="Gets the page categories for a given page by the postId">
			
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Category.CategoryId as CategoryId, 
				Category.CategorySubLevel as CategorySubLevel, 
				Category.Category as Category, 
				Category.CategoryDesc as CategoryDesc, 
				Category.CategoryThumbnail as CategoryThumbnail, 
				Category.CategoryLink as CategoryLink
			)
			FROM Category as Category INNER JOIN
			PostCategoryLookup as PostCategoryLookup ON Category.CategoryId = PostCategoryLookup.CategoryRef INNER JOIN
			Post as Post ON PostCategoryLookup.PostRef = Post.PostId
			WHERE Post.IsPage = 1
			<cfif arguments.released>
				AND Post.Released = 1
			</cfif>
			<cfif arguments.pageCategoryType eq 'parent'>
				AND CategorySubLevel = 1
			<cfelseif arguments.pageCategoryType eq 'child'>
				AND CategorySubLevel > 1
			</cfif>
			<cfif len(arguments.postId)>
				AND Post.PostId = <cfqueryparam value="#arguments.postId#" cfsqltype="integer">
			</cfif>
			ORDER BY Category.Category
		</cfquery>
			
		<cfreturn Data>
	</cffunction>
			
	<cffunction name="assignCategory" access="public" returnType="numeric" output="false"
			hint="Assigns postId to a category">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the category, categoryId or the categoryUuid must be sent in --->
		<cfargument name="category" type="string" default="" required="false">
		<cfargument name="categoryId" type="numeric" default="" required="false">
		<cfargument name="categoryUuid" type="any" default="" required="false">
		
		<cfset var Data = "">
			
		<!--- Load the category object by the categoryId  --->
		<cfif len(arguments.categoryId) and isNumeric(categoryId)>
			<cfset CategoryRefObj = entityLoadByPK("Category", arguments.categoryId)>
		<cfelseif len(arguments.category)>
			<!--- Load the category object by the category  --->
			<cfset CategoryRefObj = entityLoad("Category", { Category = arguments.category }, "true" )>
		<cfelseif len(arguments.categoryUuid)>
			<!--- Load the category object with the category UUID  --->
			<cfset CategoryRefObj = entityLoad("Category", { CategoryUuid = arguments.categoryUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		
		<!--- Are both of our objects defined? The entityLoad function will only create an object if the filters match existing records. --->
		<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")>
			
			<!--- See if the relationship exists. Note: HQL does not like when the primary keys are in a cfqueryparam tag. Sigh. I think that this is OK here. --->
			<cfif isSimpleValue(arguments.postId)>
				<cfquery name="Data" dbtype="hql">
					SELECT new Map(
						PostCategoryLookupId as PostCategoryLookupId
					)
					FROM PostCategoryLookup
					WHERE 0=0
						AND CategoryRef = #CategoryRefObj.getCategoryId()#
						AND PostRef = #arguments.postId#
				</cfquery>

				<cfif arrayLen(Data)>
					<cfreturn Data[1]["PostCategoryLookupId"]>
				<cfelse><!---<cfif arrayLen(Data)>--->
					<!--- Load the entity. --->
					<cfset PostCategoryObj = entityNew("PostCategoryLookup")>
					<!--- Use the entity objects to set the data. --->
					<cfset PostCategoryObj.setCategoryRef(CategoryRefObj)>
					<cfset PostCategoryObj.setPostRef(PostRefObj)>
					<cfset PostCategoryObj.setDate(variables.blog.blogNow())>

					<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
					<cfset EntitySave(PostCategoryObj)>

					<!--- Return the categoryId --->
					<cfreturn PostCategoryObj.getPostCategoryLookupId()>
				</cfif><!---<cfif arrayLen(Data)>--->
			</cfif><!---<cfif isSimpleValue(arguments.postId)>--->
		<cfelse><!---<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")>--->
			<!--- Return a zero indicating that something went wrong. The category or post does not exist. --->
			<cfreturn 0>
		</cfif><!---<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")>--->
				
	</cffunction>
					
	<cffunction name="categoryExists" access="public" returnType="boolean" output="false"
			hint="Returns true or false if an entry exists. Used in this cfc and ProxyController.cfc to verify that the category does not exist. Also used in parses.cfm to distinquish between a category and a page when creating the param values">
		<cfargument name="categoryId" type="numeric" required="false">
		<cfargument name="categoryName" type="string" required="false">
		<cfargument name="categoryAlias" type="string" required="false">
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				CategoryId
			FROM Category
			WHERE 0=0
			<cfif isDefined("arguments.categoryId")>
				AND categoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif isDefined("arguments.categoryName")>
				AND Category = <cfqueryparam value="#arguments.categoryName#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
			<cfif isDefined("arguments.categoryAlias")>
				AND CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset categoryFound = true>
		<cfelse>
			<cfset categoryFound = false>
		</cfif>
		
		<cfreturn categoryFound>

	</cffunction>
			
	<cffunction name="postCategoryExists" access="private" returnType="boolean" output="false"
			hint="Returns true or false if the relationship between a post and a category exists. Used to determine whether to insert records into the PostCategoryLookup table in order to prevent duplicate records.">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the category, categoryId or the categoryUuid must be sent in --->
		<cfargument name="category" type="string" default="" required="false">
		<cfargument name="categoryId" type="numeric" default="" required="false">
		<cfargument name="categoryUuid" type="any" default="" required="false">
		
		<!--- Preset the data object --->
		<cfset var Data = "[]">
			
		<!--- Load the category object by the categoryId  --->
		<cfif len(arguments.categoryId) and isNumeric(categoryId)>
			<cfset CategoryRefObj = entityLoadByPK("Category", arguments.categoryId)>
		<cfelseif len(arguments.category)>
			<!--- Load the category object by the category  --->
			<cfset CategoryRefObj = entityLoad("Category", { Category = arguments.category }, "true" )>
		<cfelseif len(arguments.categoryUuid)>
			<!--- Load the category object with the category UUID  --->
			<cfset CategoryRefObj = entityLoad("Category", { CategoryUuid = arguments.categoryUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<!--- Validate the postId as it can't be inside a cfqueryparam with this ORM setup. --->
		<cfif isDefined("CategoryRefObj") and isDefined("PostRefObj") and isSimpleValue(arguments.postId)>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map(
					PostCategoryLookupId as PostCategoryLookupId
				)
				FROM PostCategoryLookup
				WHERE 0=0
					AND CategoryRef = #CategoryRefObj.getCategoryId()#
					AND PostRef = #arguments.postId#
			</cfquery>

			<cfif arrayLen(Data)>
				<cfset postCategoryExists = true>
			<cfelse>
				<cfset postCategoryExists = false>
			</cfif>
		<cfelse>
			<cfset postCategoryExists = false>
		</cfif>
		
		<cfreturn postCategoryExists>

	</cffunction>

	<cffunction name="assignCategories" access="public" returnType="void" output="false"
			hint="Assigns a postId to multiple categories">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="categoryids" type="string" required="true">

		<cfset var i=0>

		<!--- Loop through categories --->
		<cfloop index="i" from="1" to="#listLen(arguments.categoryids)#">
			<cfset assignCategory(postId=arguments.postId,categoryUuid=listGetAt(categoryids,i))>
		</cfloop>

	</cffunction>
			
	<cffunction name="addCategory" access="public" returnType="uuid" roles="admin,AddCategory,ManageCategory" output="false"
			hint="Adds a category.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="alias" type="string" required="false">

		<cfset var checkC = "">
		<cfset var uuid = createUUID()>

		<!--- Don't create multiple categories. A new child category may be created programmatically tho. --->
		<cfif categoryExists(name="#arguments.name#")>
			<cfset variables.utils.throw("#arguments.name# already exists as a category.")>
		</cfif>
			
		<!--- Create the alias if it was not sent --->
		<cfif not len(arguments.alias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the category --->
			<cfset arguments.alias = application.blog.makeAlias(arguments.category)>
		</cfif>
			
		<cftransaction>
			<!--- Load the blog table and get the first record (there only should be one record). This will pass back an object with the value of the blogId. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
			<!--- Load the entity. --->
			<cfset CategoryDbObj = entityNew("Category")>
			<!--- Use the entity objects to set the data. --->
			<cfset CategoryDbObj.setBlogRef(blogRef)>
			<cfset CategoryDbObj.setCategoryUuid(uuid)>
			<cfset CategoryDbObj.setCategoryAlias(arguments.alias)>
			<cfset CategoryDbObj.setCategory(arguments.name)>
			<cfset CategoryDbObj.setDate(variables.blog.blogNow())>

			<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
			<cfset EntitySave(CategoryDbObj)>
		</cftransaction>
				
		<!--- Delete the cached archives pods --->
		<cfset variables.blog.flushGalaxieCache(type='category')>

		<cfreturn id>
	</cffunction>

	<cffunction name="saveCategory" access="public" returnType="numeric" output="false"
			hint="Saves a category.">
		<!--- Pass in the categoryId if you want to update the record. The category is always required. --->
		<cfargument name="categoryId" type="any" default="" required="false">
		<cfargument name="parentCategoryId" type="any" default="0" required="false">
		<cfargument name="categoryUuid" type="any" default="" required="false" hint="Used when importing data from previous versions of BlogCfc">
		<cfargument name="category" type="string" required="true">
		<cfargument name="categoryAlias" type="string" default="" required="false">
			
		<!--- Create the alias --->
		<cfif not len(arguments.categoryAlias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the category --->
			<cfset newAlias = application.blog.makeAlias(arguments.category)>
		<cfelse>
			<!--- Check to see if the alias is formatted properly. --->
			<cfif reFind("[^[:alnum:] -]", arguments.categoryAlias)>
				<!--- The alias contains something other than letters, numbers, spaces, or hyphens. Create a new alias using the category and continue. --->
				<!--- Create a new SES friendly alias using the category --->
				<cfset newAlias = application.blog.makeAlias(arguments.category)>
			<cfelse>
				<!--- Use the provided alias --->
				<cfset newAlias = arguments.categoryAlias>
			</cfif>
		</cfif>
					
		<!--- See if the record exists --->
		<cfset getCategory = this.getCategory(category=arguments.category)>
		<cfif arrayLen(getCategory) and isNumeric(getCategory[1]["CategoryId"])>
			<!--- Set the categoryId --->
			<cfset arguments.categoryId = getCategory[1]["CategoryId"]>
		</cfif>
		
		<!--- Insert or update the record. --->
		<cfif len(arguments.categoryId)>
			<cftransaction>
				<!--- Update the record. --->
				<cfquery name="Data" dbtype="hql">
					UPDATE Category
					SET
					<cfif len(arguments.categoryUuid)>
						CategoryUuid = <cfqueryparam value="#arguments.categoryUuid#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
					<cfif len(arguments.categoryAlias)>
						CategoryAlias = <cfqueryparam value="#arguments.categoryAlias#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
						ParentCategoryRef = <cfqueryparam value="#arguments.parentCategoryId#" cfsqltype="cf_sql_integer">,
						Category = <cfqueryparam value="#arguments.category#" cfsqltype="cf_sql_varchar" maxlength="50">
					WHERE 0=0
						AND CategoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="cf_sql_integer">
				</cfquery>
			</cftransaction>
			<cfreturn arguments.categoryId>
				
		<cfelse><!---<cfif len(arguments.categoryId)>--->
			
			<!--- Insert the record --->
			<cfif len(arguments.categoryUuid)>
				<cfset categoryUuid = arguments.categoryUuid>
			<cfelse>
				<cfset categoryUuid = createUUID()>
			</cfif>
			<cftransaction>
				<!--- Create a new category entity --->
				<cfset CategoryDbObj = entityNew("Category")>
				<cfset CategoryDbObj.setCategoryUuid(categoryUuid)>
				<cfset CategoryDbObj.setParentCategoryRef(arguments.parentCategoryId)>
				<cfset CategoryDbObj.setCategory(arguments.category)>
				<cfset CategoryDbObj.setCategoryAlias(newAlias)>
				<cfset CategoryDbObj.setDate(variables.blog.blogNow())> 
				<cfset CategoryDbObj.setBlogRef(application.BlogDbObj)>
				<!---Save it--->
				<cfset EntitySave(CategoryDbObj)>
			</cftransaction>
			
			<!--- Return the new Id --->
			<cfreturn CategoryDbObj.getCategoryId()>
		
		</cfif><!---<cfif len(arguments.categoryId)>--->
					
		<!--- Flush the category cache --->
		<cfset variables.blog.flushGalaxieCache(type='category')>

	</cffunction>
			
	<cffunction name="savePostCategories" access="public" returnType="string" output="false"
			hint="Attaches a list of categories to a given post.">
		<!--- Pass in the categoryId if you want to update the record. The category is always required. --->
		<cfargument name="postId" type="any" default="" required="true">
		<cfargument name="categoryIdList" type="string" required="true">
			
		<!--- Paramaterize the arguments since these are entities and can't use cfqueryparam. --->
		<cfparam name="local.thisPostId" default="#arguments.postId#" type="integer" maxlength="9">
		<cfparam name="local.thisCategoryIdList" default="#arguments.categoryIdList#" type="string" maxlength="35">
		<cfparam name="local.thisBlogId" default="#application.BlogDbObj.getBlogId()#" type="integer" maxlength="9">
	
		<!--- Debugging carriage. Set output to true when debugging. You will have json errors when debugging due to the extra white space --->
		<cfset debug = 0>
			
		<!--- Validation --->
		<cfif !isNumeric(thisPostId)>
			<cfset variables.utils.throw("'#thisPostId#' must be numeric.")>
		</cfif>
		<cfif !isNumeric(thisBlogId)>
			<cfset variables.utils.throw("'#thisBlogId#' must be numeric.")>
		</cfif>

		<!---******************************************************************************************************** 
			Delete categories that are no longer used
		*********************************************************************************************************--->

		<!--- Note: 'PostCategoryLookup.CategoryRef as CategoryId' alone brings back the entire category entity object. --->
		<cfquery name="getCategoriesNotInList" dbtype="hql">
			SELECT new Map (
				PostCategoryLookup.CategoryRef.CategoryId as CategoryId
			)
			FROM  
				PostCategoryLookup as PostCategoryLookup
				JOIN PostCategoryLookup.CategoryRef as Category
				JOIN PostCategoryLookup.PostRef as Post
			WHERE 
				PostCategoryLookup.PostRef = #thisPostId#
				AND PostCategoryLookup.CategoryRef NOT IN (#thisCategoryIdList#)
				AND Post.BlogRef = #thisBlogId#		
		</cfquery>

		<!--- Loop through the recordset and delete these records in the PostCategoryLookup table. Unfortunately there is no clean way that I know of to get a value list from an Orm query, so we will do this one by one. --->
		<cfif arrayLen(getCategoriesNotInList)>
			<cfloop from="1" to="#arrayLen(getCategoriesNotInList)#" index="i">
				<cfset categoryId = getCategoriesNotInList[i]["CategoryId"]>
				<cfif debug><cfdump var="#categoryId#"></cfif>
				<!--- 2026-09-30: this used to delete CategoryRef = #categoryId# for every post on the entire site,
				not just this one - the SELECT above already scopes "categories no longer on this post" to
				PostCategoryLookup.PostRef = #thisPostId#, but the DELETE that ran per category it found was
				missing that same PostRef condition, so saving ANY post that dropped a category (or simply never
				resubmitted one, eg. a stale/missing option in the category multiselect's own datasource) wiped
				that category off every post site-wide that had ever been tagged with it. Confirmed live: the
				site's "Tech" category (a parent with several posts also directly tagged with a child category
				like "ColdFusion and Lucee") lost every historical post except the ones saved after this bug was
				triggered. See [[savepostcategories-global-delete-bug-2026-09-30]]. --->
				<cfquery name="deleteExcessCategories" dbtype="hql">
					DELETE
					FROM
						PostCategoryLookup as PostCategoryLookup
					WHERE
						PostCategoryLookup.PostRef = #thisPostId#
						AND PostCategoryLookup.CategoryRef = #categoryId#
				</cfquery>
			</cfloop>
		</cfif>

		<!---******************************************************************************************************** 
			Determine whether to insert or update the record
		*********************************************************************************************************--->

		<!--- Create a counter --->
		<cfset categoryListCounter = 1>
			
		<!--- Loop through the new category id list. There can be multple categories in this list- the first catgory found is a parent category and every category found later is a subcategory. --->
		<cfloop list="#categoryIdList#" index="i">
			
			<!--- Reset the getPostCategory array prior to making a new query --->
			<cfset getPostCategory = []>
				
			<!--- Determine if this is a parent or child category --->
			<cfif categoryListCounter eq 1>
				<cfset parentCategory = true>
				<!--- The parentCategoryId is 0 --->
				<cfset parentCategoryId = 0>
			<cfelse>
				<cfset parentCategory = false>
				<!--- Get the parentCategoryId, which is the previous CategoryId in the list. --->
				<cfset parentCategoryId = listGetAt(categoryIdList, categoryListCounter-1)>
			</cfif>
			<cfif debug><cfoutput>i:#i# categoryListCounter:#categoryListCounter# parentCategory:#parentCategory# parentCategoryId:#parentCategoryId#</cfoutput><br/></cfif>

			<!--- 
			Determine if this is record is already in the PostCategoryLookup table. However, we also need to get the proper sublevel so we will make a preliminary query based upon the category counter.
			Note: 'PostCategoryLookup.CategoryRef as CategoryId' alone brings back the entire category entity object. 
			--->
			<cfquery name="getPostCategoryAndSubLevel" dbtype="hql">
				SELECT new Map (
					PostCategoryLookup.PostCategoryLookupId as PostCategoryLookupId
				)
				FROM  
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
				WHERE 
					PostCategoryLookup.PostRef = #thisPostId#
					AND Post.BlogRef = #thisBlogId#		
			</cfquery>
			<cfif debug><cfdump var="#getPostCategoryAndSubLevel#"></cfif>
					
			<!--- Try to get the proper Id by the sublevel --->
			<cfif categoryListCounter lte arrayLen(getPostCategoryAndSubLevel)>
				<cfset thisPostCategoryId = getPostCategoryAndSubLevel[categoryListCounter]["PostCategoryLookupId"]>
				<cfif debug><br/>thisPostCategoryId: <cfoutput>#thisPostCategoryId#</cfoutput><br/></cfif>
					
				<!--- Get the data --->
				<cfquery name="getPostCategory" dbtype="hql">
					SELECT new Map (
						PostCategoryLookup.PostCategoryLookupId as PostCategoryLookupId,
						PostCategoryLookup.CategoryRef.CategoryId as CategoryId,
						PostCategoryLookup.CategoryRef.Category as Category
					)
					FROM  
						PostCategoryLookup as PostCategoryLookup
						JOIN PostCategoryLookup.CategoryRef as Category
						JOIN PostCategoryLookup.PostRef as Post
					WHERE 
						PostCategoryLookup.PostRef = #thisPostId#
						AND PostCategoryLookup.PostCategoryLookupId = #thisPostCategoryId#
						AND Post.BlogRef = #thisBlogId#		
				</cfquery>
				<!---
				Test query
				SELECT     
					PostCategoryLookup.PostCategoryLookupId, 
					Category.ParentCategoryRef, 
					Category.CategorySubLevel, 
					Category.Category
				FROM        PostCategoryLookup INNER JOIN
					  Category ON PostCategoryLookup.CategoryRef = Category.CategoryId
				WHERE PostCategoryLookup.PostRef = 4153
				--->
					
			<cfelse>
				<!--- Set the getPostCategory to null in order to insert a new record. --->
				<cfset getPostCategory = []>
			</cfif>
				
			<cfif debug><cfdump var="#getPostCategory#"><br/></cfif>

			<!---******************************************************************************************************** 
					If the record is not found, insert it into the PostCategoryLookup table. Otherwise leave the current record intact
			*********************************************************************************************************--->
			<cfif arrayLen(getPostCategory) eq 0>
				<cfif debug>Inserting new category <cfoutput>i:#i#</cfoutput><br/><br/></cfif>
				<!--- Load the entities that will be used to populate the PostCategoryLookup entity --->
				<cfset PostDbObj = entityLoadByPK("Post", postId)>
				
				<!---******************************************************************************************************** 

					Update the ParentCategoryRef into the category table
				*********************************************************************************************************--->
				<cftransaction>
					<!--- Get a reference to the category entity --->
					<cfset CategoryDbObj = entityLoadByPK("Category", i)>
					<!--- Update the parentCategoryRef... --->
					<cfset CategoryDbObj.setParentCategoryRef(parentCategoryId)>
					<!--- And save the entity --->
					<cfset EntitySave(CategoryDbObj)>
				</cftransaction>
				
				<!---******************************************************************************************************** 
					Now, create a new post lookup entity
				*********************************************************************************************************--->
				<cftransaction>
					<cfset PostCategoryLookupDbObj = entityNew("PostCategoryLookup")>
					<cfset PostCategoryLookupDbObj.setPostRef(PostDbObj)>
					<cfset PostCategoryLookupDbObj.setCategoryRef(CategoryDbObj)>
					<cfset CategoryDbObj.setCategorySubLevel(categoryListCounter)>
					<cfset PostCategoryLookupDbObj.setDate(variables.blog.blogNow())>
					<!--- Save it --->
					<cfset EntitySave(PostCategoryLookupDbObj)>
				</cftransaction>
					
			<!---******************************************************************************************************** 
					Update the category and PostCategoryLookup tables. 
			*********************************************************************************************************--->
			<cfelse>
				
				<cfif debug><cfoutput>Updating record. i:#i# getPostCategory[1]["Category"]:#getPostCategory[1]["Category"]# PostCategoryLookupId:#getPostCategory[1]["PostCategoryLookupId"]#</cfoutput><br/><br/></cfif>
				
				<!--- Update the ParentCategoryRef and SubLevel into the category table --->
				<cftransaction>
					<!--- Get a reference to the category entity --->
					<cfset CategoryDbObj = entityLoadByPK("Category", i)>
					<!--- Update the parentCategoryRef... --->
					<cfset CategoryDbObj.setParentCategoryRef(parentCategoryId)>
					<!--- Update the sublevel --->
					<cfset CategoryDbObj.setCategorySubLevel(categoryListCounter)>
					<!--- And save the entity --->
					<cfset EntitySave(CategoryDbObj)>
				</cftransaction>
					
				<!--- Update the existing post category lookup record. This needs to be done as the category order may have been changed --->
				<cftransaction>
					<cfset PostCategoryLookupDbObj = entityLoadByPk("PostCategoryLookup", getPostCategory[1]["PostCategoryLookupId"])>
					<cfset PostCategoryLookupDbObj.setCategoryRef(CategoryDbObj)>
					<cfset PostCategoryLookupDbObj.setDate(variables.blog.blogNow())>
					<!--- Save it --->
					<cfset EntitySave(PostCategoryLookupDbObj)>
				</cftransaction>
						
			</cfif>
			<!--- Increment our counter --->
			<cfset categoryListCounter = categoryListCounter + 1>
		</cfloop>
						
		<!--- flush the cache by deleting the cached post files --->
		<cfset variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#')>
		
		<cfreturn arguments.categoryIdList>

	</cffunction>
					
	<cffunction name="removeCategory" access="public" returnType="void" output="false"
			hint="Deletes a relationshp between a post and a category.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="categoryid" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		<!--- Load the category object --->
		<cfset CategoryDbObj = entityLoad("Category", { CategoryUuid = arguments.categoryid }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostCategoryLookup
			WHERE PostRef = #PostDbObj#
			AND CategoryRef = #CategoryDbObj#
		</cfquery>
			
		<!--- flush the cache by deleting the cached archives pods --->
		<cfset variables.blog.flushGalaxieCache(type='category')>

	</cffunction>

	<cffunction name="removeCategories" access="public" returnType="void" output="false"
			hint="Remove all categories from an entry.">
		<cfargument name="postId" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostCategoryLookup
			WHERE PostRef = #PostDbObj#
		</cfquery>
			
		<!--- flush the cache by deleting the cached archives pods --->
		<cfset variables.blog.flushGalaxieCache(type='category')>

	</cffunction>

	<cffunction name="deleteCategory" access="public" returnType="void" roles="admin,ManageCategories" output="false"
			hint="Deletes a category.">
		<cfargument name="id" type="uuid" required="true">
			
		<!--- Load the Category entity by the CategoryUuid --->
		<cfset CategoryDbObj = entityLoad("Category", { CategoryUuid = arguments.id }, "true" )>
		<!--- Delete this record --->
		<cfset EntityDelete(CategoryDbObj)>
		<!--- And delete the variable to ensure that the record is deleted from ORM memory. --->
		<cfset void = structDelete( variables, "CategoryDbObj" )>
			
		<!--- flush the cache by deleting the cached archives pods --->
		<cfset variables.blog.flushGalaxieCache(type='category')>

	</cffunction>
				
	<!--- Used with the pages pod --->
	<cffunction name="getPagesByCategoryId" access="public" returntype="array" output="false"
		hint="Returns the pages from the post table">
		<cfargument name="categoryId" type="string" required="true" default="" hint="Gets the pages by a given categoryId">
		<cfargument name="type" type="string" required="false" default="active" hint="Get 'active' pages, or 'all'">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (       
				Post.PostId as PostId,
				Post.IsPage as IsPage,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted
			)
			FROM    
				Post as Post INNER JOIN
				PostCategoryLookup as PostCategoryLookup ON Post.PostId = PostCategoryLookup.PostRef INNER JOIN
				Category as Category ON PostCategoryLookup.CategoryRef = Category.CategoryId
			WHERE        (Post.IsPage = 1) 
			AND (Category.CategoryId = <cfqueryparam value="#arguments.categoryId#" cfsqltype="integer">)
			<cfif arguments.type eq 'active'>
				AND (Post.Released = <cfqueryparam value="1" cfsqltype="cf_sql_bit">)
			</cfif>
			AND (Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">)
			ORDER BY Post.Title
		</cfquery>
		
		<cfreturn Data>
			
	</cffunction>
</cfcomponent>
