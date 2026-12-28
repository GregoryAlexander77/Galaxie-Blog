component displayName="Categories" output="true" hint="Categories and which posts are in them. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.categories." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //************************************************************************************************************
	// 		Categories
	// //**************************************************************************************************************

	public array function getCategory(string categoryId="", string parentCategoryId="", string categoryUuid="", string category="", string categoryAlias="") output="false" hint="Returns an array containing the category name and alias for a specific blog entry. This is used in coreLogic.cfm, blogContentHtml.cfm, adminInterface.cfm, parsesses.cfm and xmlpc.cfm along with other places." {
		// All of the types are strings as empty strings are passed in
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategorySubLevel as CategorySubLevel,
				Category.CategoryName as Category,
				Category.CategoryName as CategoryDesc,
				Category.CategoryAlias as CategoryAlias,
				Category.CategoryUuid as CategoryUuid
				)
				FROM Category as Category
				WHERE 0=0 ");
			if (len(arguments.categoryId)) {
				writeOutput(" AND CategoryId = ");
				cfqueryparam(value=arguments.categoryId, cfsqltype="cf_sql_integer");
			}
			if (len(arguments.categoryUuid)) {
				writeOutput(" AND CategoryUuid = ");
				cfqueryparam(value=arguments.categoryUuid, cfsqltype="cf_sql_varchar", maxlength="75");
			}
			if (len(arguments.category)) {
				writeOutput(" AND Category.CategoryName = ");
				cfqueryparam(value=arguments.category, cfsqltype="cf_sql_varchar", maxlength="125");
			}
			if (len(arguments.categoryAlias)) {
				writeOutput(" AND CategoryAlias = ");
				cfqueryparam(value=arguments.categoryAlias, cfsqltype="cf_sql_varchar", maxlength="75");
			}
			if (len(arguments.parentCategoryId)) {
				writeOutput(" AND ParentCategoryRef = ");
				cfqueryparam(value=arguments.parentCategoryId, cfsqltype="cf_sql_integer");
			}
			writeOutput(" AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getCategories(boolean parentCategory="false", boolean childCategory="false") output="false" hint="Returns a query containing all of the categories as well as their count for a specified blog. This is uses in the search.cfm, searchResults.cfm, ProxyController.cfc, adminInterface.cfm and blogContentHtml.cfm templates" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var categoryId = "";
		var getAllCategoryPostCounts = "";
		var i = "";
		var postCount = "";
		var postCountByCategoryId = "";
		var getCategories = [];
		var getTotal = "";
		cfquery(name="getCategories", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategoryUuid as CategoryUuid,
				Category.CategoryName as Category,
				Category.CategoryAlias as CategoryAlias,
				'' as PostCount
				)
				FROM
				Category as Category
				WHERE
				0=0 ");
			if (arguments.parentCategory) {
				writeOutput(" AND ParentCategoryRef = 0 ");
			}
			if (arguments.childCategory) {
				writeOutput(" AND ParentCategoryRef > 0 ");
			}
			writeOutput(" AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY Category.CategoryName ");
		}
		if (application.oracleEmptyText ?: false) { getCategories = application.emptyTextObj.fix(getCategories); }
		// cfdump var="#getCategories#"
		// Get the post count for every category in a single query instead of running one query per category in a loop. Originally this ran a separate HQL query per category (an N+1 pattern) from within a loop - since this function is called on essentially every page view (via topMenuHtml.cfm), that meant many small queries per request hammering the Post/PostCategoryLookup/Category tables, which showed up in production as SQL Server deadlocks (org.hibernate.exception.LockAcquisitionException) under concurrent traffic. Getting every count in one round trip removes that contention.
		if (arrayLen(getCategories)) {
			cfquery(name="getAllCategoryPostCounts", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Category.CategoryId as CategoryId,
					count(Post.PostId) as PostCount
					)
					FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
					WHERE
					Post.Released = true
					AND Post.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					#variables.blog.shownLanguagesHql()#
					GROUP BY
					Category.CategoryId ");
			}
			if (application.oracleEmptyText ?: false) { getAllCategoryPostCounts = application.emptyTextObj.fix(getAllCategoryPostCounts); }
			// Build a CategoryId -> PostCount lookup so every category can be populated in a single pass.
			postCountByCategoryId = structNew();
			cfloop(from="1", to=arrayLen(getAllCategoryPostCounts), index="i") {
				postCountByCategoryId[getAllCategoryPostCounts[i]["CategoryId"]] = getAllCategoryPostCounts[i]["PostCount"];
			}
			cfloop(from="1", to=arrayLen(getCategories), index="i") {
				categoryId = getCategories[i]["CategoryId"];
				// Set the post count
				if (structKeyExists(postCountByCategoryId, categoryId) and isNumeric(postCountByCategoryId[categoryId])) {
					postCount = postCountByCategoryId[categoryId];
				} else {
					postCount = 0;
				}
				// Modify the array values and add the post count
				getCategories[i]["PostCount"] = postCount;
			}
		}
		// cfif arrayLen(getCategories)
		return getCategories;
	}

	public array function getCategoriesForGrid(string category="", string alias="", string date="") output="false" hint="Returns a query containing all of the categories as well as their count for a specified blog. This is used in ProxyController.cfc and the categories grid" {
		var getCategories = [];
		var getTotal = "";
		// Note: caching may no longer be necessary here as the new ORM logic should fix some of the performance issues of the original ad-hoc BlogCfc query.
		if (structKeyExists(variables, "categoryCache") and arguments.usecache) {
			return variables.categoryCache;
		}
		cfquery(name="getCategories", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.CategoryUuid as CategoryUuid,
				Category.CategoryName as Category,
				Category.CategoryAlias as CategoryAlias,
				'' as PostCount,
				Category.Date as Date
				)
				FROM
				Category as Category
				WHERE
				0=0 ");
			if (arguments.category neq '') {
				writeOutput(" AND Category.CategoryName LIKE ");
				cfqueryparam(value="%#arguments.category#%");
			}
			if (arguments.alias neq '') {
				writeOutput(" AND Category.CategoryAlias LIKE ");
				cfqueryparam(value="%#arguments.alias#%");
			}
			if (arguments.date neq '') {
				// The date as text (2026-12-27): a date compared with LIKE failed on every engine ("cannot be converted to a date").
				writeOutput(" AND cast(Category.Date as string) LIKE ");
				cfqueryparam(value="%#arguments.date#%");
			}
			writeOutput(" AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY Category.CategoryName ");
		}
		if (application.oracleEmptyText ?: false) { getCategories = application.emptyTextObj.fix(getCategories); }
		// cfdump var="#getCategories#"
		// Get the post count for every category in a single query instead of running one query per category in a loop (see getCategories() above, which had the identical N+1 pattern and was fixed for the same reason - production SQL Server deadlocks under concurrent traffic). This grid is admin-only/lower-traffic than getCategories(), but it's the same defect so it's fixed the same way.
		if (arrayLen(getCategories)) {
			cfquery(name="getAllCategoryPostCounts", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Category.CategoryId as CategoryId,
					count(Post.PostId) as PostCount
					)
					FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
					WHERE
					Post.Released = true
					AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					#variables.blog.shownLanguagesHql()#
					GROUP BY
					Category.CategoryId ");
			}
			if (application.oracleEmptyText ?: false) { getAllCategoryPostCounts = application.emptyTextObj.fix(getAllCategoryPostCounts); }
			// Build a CategoryId -> PostCount lookup so every category can be populated in a single pass.
			postCountByCategoryId = structNew();
			cfloop(from="1", to=arrayLen(getAllCategoryPostCounts), index="i") {
				postCountByCategoryId[getAllCategoryPostCounts[i]["CategoryId"]] = getAllCategoryPostCounts[i]["PostCount"];
			}
			cfloop(from="1", to=arrayLen(getCategories), index="i") {
				categoryId = getCategories[i]["CategoryId"];
				// Set the post count
				if (structKeyExists(postCountByCategoryId, categoryId)) {
					postCount = postCountByCategoryId[categoryId];
				} else {
					postCount = 0;
				}
				// postCount: cfoutput#postCount#cfoutput
				// Modify the array values and add the post count
				getCategories[i]["PostCount"] = postCount;
			}
		}
		// cfif arrayLen(getCategories)
		return getCategories;
	}

	public array function getCategoriesForPost(required numeric postId) output="false" hint="Returns a array containing all of the categories for a specific blog entry. Used in the adminInterface.cfm template" {
		var Data = "[]";
		if (not variables.blog.posts.postExists(arguments.postId) and !isNumeric(arguments.postId)) {
			variables.utils.throw("'#arguments.postId#' does not exist.");
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.ParentCategoryRef as ParentCategoryRef,
				Category.CategoryUuid as CategoryUuid,
				Category.CategoryName as Category
				)
				FROM
				PostCategoryLookup as PostCategoryLookup,
				Category as Category
				WHERE
				PostCategoryLookup.CategoryRef.CategoryId = Category.CategoryId
				AND PostCategoryLookup.PostRef.PostId = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getCategoriesByPostId(required numeric postId) output="false" hint="Returns the categories for a given post id. Used in the blogContentHtml.cfm and Blog.cfc templates" {
		var Data = "[]";
		if (isNumeric(postId)) {
			// Get the categories.
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Category.CategoryId as CategoryId,
					Category.ParentCategoryRef as ParentCategoryRef,
					Category.CategorySubLevel as CategorySubLevel,
					Category.CategoryUuid as CategoryUuid,
					Category.CategoryName as Category
					)
					FROM
					PostCategoryLookup as PostCategoryLookup,
					Category as Category
					WHERE
					PostCategoryLookup.CategoryRef.CategoryId = Category.CategoryId ");
				writeOutput(" AND PostCategoryLookup.PostRef.PostId = #arguments.postId# ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		}
		// cfif isNumeric(postId)
		return Data;
	}

	public string function getCategoryIdByCategoryAlias(required string categoryAlias) output="false" hint="Returns the categoryId, if it exists, using the category alias. This is used on the RSS feed when an alias is used in the catId URL" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Category.CategoryId as CategoryId
				)
				FROM Category as Category
				WHERE 0=0
				AND CategoryAlias = ");
			cfqueryparam(value=arguments.categoryAlias, cfsqltype="cf_sql_varchar", maxlength="75");
			writeOutput(" AND Category.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			return Data[1]["CategoryId"];
		} else {
			return 0;
		}
	}

	public string function getCategoryList(required string listType hint="Either categoryList, categoryIdList, or categoryAliasList. This is  used in the add category admin UI") output="false" hint="Returns a list of category id's or names depending upon the listType argument." {
		// The alias makes Hibernate 6 (BoxLang) read Category as the property, not the entity (2026-12-10).
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				c.CategoryId as CategoryId,
				c.CategoryName as Category,
				c.CategoryDesc as CategoryDesc,
				c.CategoryAlias as CategoryAlias
				
				)
				FROM Category c
				WHERE
				c.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arguments.listType eq 'categoryIdList') {
			param name="local.categoryIdList" default="";
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						categoryIdList = categoryIdList & Data[i]["CategoryId"] & ",";
					} else {
						categoryIdList = categoryIdList & Data[i]["CategoryId"];
					}
				}
			}
			// Return the list of id's
			return categoryIdList;
		} else if (listType eq 'categoryList') {
			param name="local.categoryList" default="";
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						categoryList = categoryList & Data[i]["Category"] & ",";
					} else {
						categoryList = categoryList & Data[i]["Category"];
					}
				}
			}
			// Return the list of categories
			return categoryList;
		} else if (arguments.listType eq 'categoryAliasList') {
			param name="local.categoryAliasList" default="";
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						categoryAliasList = categoryAliasList & Data[i]["CategoryAlias"] & ",";
					} else {
						categoryAliasList = categoryAliasList & Data[i]["CategoryAlias"];
					}
				}
			}
			// Return the list of id's
			return categoryAliasList;
		}
	}

	function getParentCategoryQuery(required any categoryId hint="Pass in the initial cateoryId to start things off", any parentCategoriesQuery="" hint="this is the final list that will be returned when there are no more parentCategoryId's left") hint="Finds and returns a query object of the parent categories to generate breadcrumb navigation." {
		// Note: this argument is *not* used externally but called within this function recursively
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var category = "";
		var categoryLevel = "";
		var categoryList = "";
		var getCategory = "";
		var parentCategoryId = "";
		// Example usage:
		// cfset categoryList = getParentCategoryQuery(56,'')
		// cfdump var="#categoryList#"
		// Set the parentCategoriesQuery variable
		parentCategoriesQuery = arguments.parentCategoriesQuery;
		// Get the current category (this is a HQL array)
		getCategory = application.blog.categories.getCategory(categoryId=arguments.categoryId);
		// Extract the data
		if (arrayLen(getCategory)) {
			parentCategoryId = getCategory[1]["ParentCategoryRef"];
			categoryId = getCategory[1]["CategoryId"];
			category = getCategory[1]["Category"];
			categoryLevel = getCategory[1]["CategorySubLevel"];
			// Create a new three-column query, specifying the column data types. Note: don't use len() here to test for existence as its a copmlex object
			if (not isQuery(parentCategoriesQuery)) {
				parentCategoriesQuery = queryNew("CategoryId, ParentCategoryId, Category, CategoryLink, CategoryLevel", "integer, integer, varchar, varchar, integer");
				// Create new rows in the query. We need as many rows as we have category levels
				queryAddRow(parentCategoriesQuery, categoryLevel);
			}
			// cfif not isQuery(parentCategoriesQuery)
			// Fallback condition
			if (parentCategoriesQuery.recordcount gte 7) {
				// There should never be more than 7 rows in this query. Send the data back as is.
				return parentCategoriesQuery;
			} else {
				// cfif parentCategoriesQuery.recordcount gte 7
				// Set the values of the cells in the query
				querySetCell(parentCategoriesQuery, "CategoryId", categoryId, categoryLevel);
				querySetCell(parentCategoriesQuery, "ParentCategoryId", parentCategoryId, categoryLevel);
				querySetCell(parentCategoriesQuery, "Category", category, categoryLevel);
				querySetCell(parentCategoriesQuery, "CategoryLink", application.blog.makeCategoryLink(categoryId), categoryLevel);
				querySetCell(parentCategoriesQuery, "CategoryLevel", categoryLevel, categoryLevel);
				// If there is a parentCategoryId, call this function recursively and pass in the new parentCategoryId. Otherwise, return the categoryIdList. Note: we must use a cfreturn to call the function recursively, otherwise the categoryIdList will not be returned properly.
				if (parentCategoryId) {
					return getParentCategoryQuery(parentCategoryId,parentCategoriesQuery);
				} else {
					return parentCategoriesQuery;
				}
			}
			// cfif parentCategoriesQuery.recordcount gte 7
		} else {
			// cfif arrayLen(getCategory)
			// Return the empty parentCategoriesQuery
			return parentCategoriesQuery;
		}
		// cfif arrayLen(getCategory)
	}

	public array function getPageCategories(string pageCategoryType="all" hint="Determines if we should only get the 'parent', 'child' or 'all' of the page categories.", boolean released="true" hint="Only get released categories?", string postId="" hint="Gets the page categories for a given page by the postId") output="false" hint="Gets all of the categories used by pages." {
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Category.CategoryId as CategoryId,
				Category.CategorySubLevel as CategorySubLevel,
				Category.CategoryName as Category,
				Category.CategoryDesc as CategoryDesc,
				Category.CategoryThumbnail as CategoryThumbnail,
				Category.CategoryLink as CategoryLink
				)
				FROM Category as Category INNER JOIN
				PostCategoryLookup as PostCategoryLookup ON Category.CategoryId = PostCategoryLookup.CategoryRef.CategoryId INNER JOIN
				Post as Post ON PostCategoryLookup.PostRef.PostId = Post.PostId
				WHERE Post.IsPage = true ");
			if (arguments.released) {
				writeOutput(" AND Post.Released = true ");
			}
			if (arguments.pageCategoryType eq 'parent') {
				writeOutput(" AND CategorySubLevel = 1 ");
			} else if (arguments.pageCategoryType eq 'child') {
				writeOutput(" AND CategorySubLevel > 1 ");
			}
			if (len(arguments.postId)) {
				writeOutput(" AND Post.PostId = ");
				cfqueryparam(value=arguments.postId, cfsqltype="integer");
			}
			writeOutput(" ORDER BY Category.CategoryName ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public numeric function assignCategory(required numeric postId, string category="", numeric categoryId="", any categoryUuid="") output="false" hint="Assigns postId to a category" {
		// Either the category, categoryId or the categoryUuid must be sent in
		var Data = "";
		// Load the category object by the categoryId
		if (len(arguments.categoryId) and isNumeric(categoryId)) {
			CategoryRefObj = entityLoadByPK("Category", arguments.categoryId);
		} else if (len(arguments.category)) {
			// Load the category object by the category
			CategoryRefObj = entityLoad("Category", { CategoryName = arguments.category }, "true" );
		} else if (len(arguments.categoryUuid)) {
			// Load the category object with the category UUID
			CategoryRefObj = entityLoad("Category", { CategoryUuid = arguments.categoryUuid }, "true" );
		}
		// Get the Post Id
		PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Are both of our objects defined? The entityLoad function will only create an object if the filters match existing records.
		if (isDefined("CategoryRefObj") and isDefined("PostRefObj")) {
			// See if the relationship exists. Note: HQL does not like when the primary keys are in a cfqueryparam tag. Sigh. I think that this is OK here.
			if (isSimpleValue(arguments.postId)) {
				cfquery(name="Data", dbtype="hql") {
					writeOutput(" SELECT new Map(
						PostCategoryLookupId as PostCategoryLookupId
						)
						FROM PostCategoryLookup as PostCategoryLookup
						WHERE 0=0
						AND PostCategoryLookup.CategoryRef.CategoryId = #CategoryRefObj.getCategoryId()#
						AND PostCategoryLookup.PostRef.PostId = #arguments.postId# ");
				}
				if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
				if (arrayLen(Data)) {
					return Data[1]["PostCategoryLookupId"];
				} else {
					// cfif arrayLen(Data)
					// Load the entity.
					PostCategoryObj = entityNew("PostCategoryLookup");
					// Use the entity objects to set the data.
					PostCategoryObj.setCategoryRef(CategoryRefObj);
					PostCategoryObj.setPostRef(PostRefObj);
					PostCategoryObj.setDate(variables.blog.blogNow());
					// Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved.
					EntitySave(PostCategoryObj);
					// Return the categoryId
					return PostCategoryObj.getPostCategoryLookupId();
				}
				// cfif arrayLen(Data)
			}
			// cfif isSimpleValue(arguments.postId)
		} else {
			// cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")
			// Return a zero indicating that something went wrong. The category or post does not exist.
			return 0;
		}
		// cfif isDefined("CategoryRefObj") and isDefined("PostRefObj")
	}

	public boolean function categoryExists(numeric categoryId, string categoryName, string categoryAlias) output="false" hint="Returns true or false if an entry exists. Used in this cfc and ProxyController.cfc to verify that the category does not exist. Also used in parses.cfm to distinquish between a category and a page when creating the param values" {
		// The alias makes Hibernate 6 (BoxLang) read Category as the property, not the entity (2026-12-10).
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT
				c.CategoryId
				FROM Category c
				WHERE 0=0 ");
			if (isDefined("arguments.categoryId")) {
				writeOutput(" AND categoryId = ");
				cfqueryparam(value=arguments.categoryId, cfsqltype="cf_sql_varchar", maxlength="35");
			}
			if (isDefined("arguments.categoryName")) {
				writeOutput(" AND c.CategoryName = ");
				cfqueryparam(value=arguments.categoryName, cfsqltype="cf_sql_varchar", maxlength="100");
			}
			if (isDefined("arguments.categoryAlias")) {
				writeOutput(" AND CategoryAlias = ");
				cfqueryparam(value=arguments.categoryAlias, cfsqltype="cf_sql_varchar", maxlength="75");
			}
			writeOutput(" AND c.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			categoryFound = true;
		} else {
			categoryFound = false;
		}
		return categoryFound;
	}

	private boolean function postCategoryExists(required numeric postId, string category="", numeric categoryId="", any categoryUuid="") output="false" hint="Returns true or false if the relationship between a post and a category exists. Used to determine whether to insert records into the PostCategoryLookup table in order to prevent duplicate records." {
		// Either the category, categoryId or the categoryUuid must be sent in
		// Preset the data object
		var Data = "[]";
		// Load the category object by the categoryId
		if (len(arguments.categoryId) and isNumeric(categoryId)) {
			CategoryRefObj = entityLoadByPK("Category", arguments.categoryId);
		} else if (len(arguments.category)) {
			// Load the category object by the category
			CategoryRefObj = entityLoad("Category", { CategoryName = arguments.category }, "true" );
		} else if (len(arguments.categoryUuid)) {
			// Load the category object with the category UUID
			CategoryRefObj = entityLoad("Category", { CategoryUuid = arguments.categoryUuid }, "true" );
		}
		// Get the Post Id
		PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Validate the postId as it can't be inside a cfqueryparam with this ORM setup.
		if (isDefined("CategoryRefObj") and isDefined("PostRefObj") and isSimpleValue(arguments.postId)) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map(
					PostCategoryLookupId as PostCategoryLookupId
					)
					FROM PostCategoryLookup as PostCategoryLookup
					WHERE 0=0
					AND PostCategoryLookup.CategoryRef.CategoryId = #CategoryRefObj.getCategoryId()#
					AND PostCategoryLookup.PostRef.PostId = #arguments.postId# ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			if (arrayLen(Data)) {
				postCategoryExists = true;
			} else {
				postCategoryExists = false;
			}
		} else {
			postCategoryExists = false;
		}
		return postCategoryExists;
	}

	public void function assignCategories(required numeric postId, required string categoryids) output="false" hint="Assigns a postId to multiple categories" {
		var i=0;
		// Loop through categories
		cfloop(index="i", from="1", to=listLen(arguments.categoryids)) {
			assignCategory(postId=arguments.postId,categoryUuid=listGetAt(categoryids,i));
		}
	}

	public uuid function addCategory(required string name, string alias) roles="admin,AddCategory,ManageCategory" output="false" hint="Adds a category." {
		var checkC = "";
		var uuid = createUUID();
		// Don't create multiple categories. A new child category may be created programmatically tho.
		if (categoryExists(name="#arguments.name#")) {
			variables.utils.throw("#arguments.name# already exists as a category.");
		}
		// Create the alias if it was not sent
		if (not len(arguments.alias)) {
			// If the alias was not sent, create a new SES friendly alias using the category
			arguments.alias = application.blog.makeAlias(arguments.category);
		}
		transaction {
			// Load the blog table and get the first record (there only should be one record). This will pass back an object with the value of the blogId.
			BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
			// Load the entity.
			CategoryDbObj = entityNew("Category");
			// Use the entity objects to set the data.
			CategoryDbObj.setBlogRef(blogRef);
			CategoryDbObj.setCategoryUuid(uuid);
			CategoryDbObj.setCategoryAlias(arguments.alias);
			CategoryDbObj.setCategoryName(arguments.name);
			CategoryDbObj.setDate(variables.blog.blogNow());
			// Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved.
			EntitySave(CategoryDbObj);
		}
		// Delete the cached archives pods
		variables.blog.flushGalaxieCache(type='category');
		return id;
	}

	public numeric function saveCategory(any categoryId="", any parentCategoryId="0", any categoryUuid="" hint="Used when importing data from previous versions of BlogCfc", required string category, string categoryAlias="") output="false" hint="Saves a category." {
		// Pass in the categoryId if you want to update the record. The category is always required.
		// Create the alias
		if (not len(arguments.categoryAlias)) {
			// If the alias was not sent, create a new SES friendly alias using the category
			newAlias = variables.blog.makeTermAddress("category", arguments.category);
		} else {
			// Check to see if the alias is formatted properly.
			if (reFind("[^[:alnum:] -]", arguments.categoryAlias)) {
				// The alias contains something other than letters, numbers, spaces, or hyphens. Create a new alias using the category and continue.
				// Create a new SES friendly alias using the category
				newAlias = variables.blog.makeTermAddress("category", arguments.category);
			} else {
				// Use the provided alias
				newAlias = arguments.categoryAlias;
			}
		}
		// See if the record exists
		local.getCategory = this.getCategory(category=arguments.category);
		if (arrayLen(getCategory) and isNumeric(getCategory[1]["CategoryId"])) {
			// Set the categoryId
			arguments.categoryId = getCategory[1]["CategoryId"];
		}
		// Insert or update the record.
		if (len(arguments.categoryId)) {
			transaction {
				// Update the record.
				cfquery(name="Data", dbtype="hql") {
					writeOutput(" UPDATE Category
						SET ");
					if (len(arguments.categoryUuid)) {
						writeOutput(" CategoryUuid = ");
						cfqueryparam(value=arguments.categoryUuid, cfsqltype="cf_sql_varchar", maxlength="75");
						writeOutput(" , ");
					}
					if (len(arguments.categoryAlias)) {
						writeOutput(" CategoryAlias = ");
						cfqueryparam(value=arguments.categoryAlias, cfsqltype="cf_sql_varchar", maxlength="75");
						writeOutput(" , ");
					}
					writeOutput(" ParentCategoryRef = ");
					cfqueryparam(value=arguments.parentCategoryId, cfsqltype="cf_sql_integer");
					writeOutput(" ,
						CategoryName = ");
					cfqueryparam(value=arguments.category, cfsqltype="cf_sql_varchar", maxlength="50");
					writeOutput(" WHERE 0=0
						AND CategoryId = ");
					cfqueryparam(value=arguments.categoryId, cfsqltype="cf_sql_integer");
				}
			}
			return arguments.categoryId;
		} else {
			// cfif len(arguments.categoryId)
			// Insert the record
			if (len(arguments.categoryUuid)) {
				categoryUuid = arguments.categoryUuid;
			} else {
				categoryUuid = createUUID();
			}
			transaction {
				// Create a new category entity
				CategoryDbObj = entityNew("Category");
				CategoryDbObj.setCategoryUuid(categoryUuid);
				CategoryDbObj.setParentCategoryRef(arguments.parentCategoryId);
				CategoryDbObj.setCategoryName(arguments.category);
				CategoryDbObj.setCategoryAlias(newAlias);
				CategoryDbObj.setDate(variables.blog.blogNow());
				// The blog's row loaded in this request (2026-12-28): BoxLang can't save with the one that the application keeps.
				CategoryDbObj.setBlogRef(entityLoadByPK("Blog", application.BlogDbObj.getBlogId()));
				// Save it
				EntitySave(CategoryDbObj);
			}
			// A name without letters or digits of ours (Chinese, Russian): category-<id>, now that it has an id.
			if (not len(newAlias)) {
				transaction {
					CategoryDbObj.setCategoryAlias(variables.blog.makeTermAddress("category", arguments.category, CategoryDbObj.getCategoryId()));
					EntitySave(CategoryDbObj);
				}
			}
			// Return the new Id
			return CategoryDbObj.getCategoryId();
		}
		// cfif len(arguments.categoryId)
		// Flush the category cache
		variables.blog.flushGalaxieCache(type='category');
	}

	public string function savePostCategories(required any postId="", required string categoryIdList) output="false" hint="Attaches a list of categories to a given post." {
		// Pass in the categoryId if you want to update the record. The category is always required.
		// Paramaterize the arguments since these are entities and can't use cfqueryparam.
		param name="local.thisPostId" default=arguments.postId type="integer" maxlength="9";
		param name="local.thisCategoryIdList" default=arguments.categoryIdList type="string" maxlength="35";
		param name="local.thisBlogId" default=application.BlogDbObj.getBlogId() type="integer" maxlength="9";
		// Debugging carriage. Set output to true when debugging. You will have json errors when debugging due to the extra white space
		debug = 0;
		// Validation
		if (!isNumeric(thisPostId)) {
			variables.utils.throw("'#thisPostId#' must be numeric.");
		}
		if (!isNumeric(thisBlogId)) {
			variables.utils.throw("'#thisBlogId#' must be numeric.");
		}
		// ********************************************************************************************************
		// 	Delete categories that are no longer used
		// *********************************************************************************************************
		// Note: 'PostCategoryLookup.CategoryRef as CategoryId' alone brings back the entire category entity object.
		cfquery(name="getCategoriesNotInList", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostCategoryLookup.CategoryRef.CategoryId as CategoryId
				)
				FROM
				PostCategoryLookup as PostCategoryLookup
				JOIN PostCategoryLookup.CategoryRef as Category
				JOIN PostCategoryLookup.PostRef as Post
				WHERE
				PostCategoryLookup.PostRef.PostId = #thisPostId#
				AND PostCategoryLookup.CategoryRef.CategoryId NOT IN (#thisCategoryIdList#)
				AND Post.BlogRef.BlogId = #thisBlogId# ");
		}
		if (application.oracleEmptyText ?: false) { getCategoriesNotInList = application.emptyTextObj.fix(getCategoriesNotInList); }
		// Loop through the recordset and delete these records in the PostCategoryLookup table. Unfortunately there is no clean way that I know of to get a value list from an Orm query, so we will do this one by one.
		if (arrayLen(getCategoriesNotInList)) {
			cfloop(from="1", to=arrayLen(getCategoriesNotInList), index="i") {
				categoryId = getCategoriesNotInList[i]["CategoryId"];
				if (debug) {
					writeDump(var=categoryId);
				}
				// 2026-09-30: this used to delete CategoryRef = #categoryId# for every post on the entire site,
				// not just this one - the SELECT above already scopes "categories no longer on this post" to
				// PostCategoryLookup.PostRef = #thisPostId#, but the DELETE that ran per category it found was
				// missing that same PostRef condition, so saving ANY post that dropped a category (or simply never
				// resubmitted one, eg. a stale/missing option in the category multiselect's own datasource) wiped
				// that category off every post site-wide that had ever been tagged with it. Confirmed live: the
				// site's "Tech" category (a parent with several posts also directly tagged with a child category
				// like "ColdFusion and Lucee") lost every historical post except the ones saved after this bug was
				// triggered. See [[savepostcategories-global-delete-bug-2026-09-30]].
				cfquery(name="deleteExcessCategories", dbtype="hql") {
					writeOutput(" DELETE
						FROM
						PostCategoryLookup as PostCategoryLookup
						WHERE
						PostCategoryLookup.PostRef.PostId = #thisPostId#
						AND PostCategoryLookup.CategoryRef.CategoryId = #categoryId# ");
				}
			}
		}
		// ********************************************************************************************************
		// 	Determine whether to insert or update the record
		// *********************************************************************************************************
		// Create a counter
		categoryListCounter = 1;
		// Loop through the new category id list. There can be multple categories in this list- the first catgory found is a parent category and every category found later is a subcategory.
		cfloop(list=categoryIdList, index="i") {
			// Reset the getPostCategory array prior to making a new query
			getPostCategory = [];
			// Determine if this is a parent or child category
			if (categoryListCounter eq 1) {
				parentCategory = true;
				// The parentCategoryId is 0
				parentCategoryId = 0;
			} else {
				parentCategory = false;
				// Get the parentCategoryId, which is the previous CategoryId in the list.
				parentCategoryId = listGetAt(categoryIdList, categoryListCounter-1);
			}
			if (debug) {
				writeOutput("i:#i# categoryListCounter:#categoryListCounter# parentCategory:#parentCategory# parentCategoryId:#parentCategoryId#");
				writeOutput("<br/>");
			}
			// Determine if this is record is already in the PostCategoryLookup table. However, we also need to get the proper sublevel so we will make a preliminary query based upon the category counter.
			// Note: 'PostCategoryLookup.CategoryRef as CategoryId' alone brings back the entire category entity object.
			cfquery(name="getPostCategoryAndSubLevel", dbtype="hql") {
				writeOutput(" SELECT new Map (
					PostCategoryLookup.PostCategoryLookupId as PostCategoryLookupId
					)
					FROM
					PostCategoryLookup as PostCategoryLookup
					JOIN PostCategoryLookup.CategoryRef as Category
					JOIN PostCategoryLookup.PostRef as Post
					WHERE
					PostCategoryLookup.PostRef.PostId = #thisPostId#
					AND Post.BlogRef.BlogId = #thisBlogId# ");
			}
			if (application.oracleEmptyText ?: false) { getPostCategoryAndSubLevel = application.emptyTextObj.fix(getPostCategoryAndSubLevel); }
			if (debug) {
				writeDump(var=getPostCategoryAndSubLevel);
			}
			// Try to get the proper Id by the sublevel
			if (categoryListCounter lte arrayLen(getPostCategoryAndSubLevel)) {
				thisPostCategoryId = getPostCategoryAndSubLevel[categoryListCounter]["PostCategoryLookupId"];
				if (debug) {
					writeOutput("<br/>thisPostCategoryId: ");
					writeOutput("#thisPostCategoryId#");
					writeOutput("<br/>");
				}
				// Get the data
				cfquery(name="getPostCategory", dbtype="hql") {
					writeOutput(" SELECT new Map (
						PostCategoryLookup.PostCategoryLookupId as PostCategoryLookupId,
						PostCategoryLookup.CategoryRef.CategoryId as CategoryId,
						PostCategoryLookup.CategoryRef.CategoryName as Category
						)
						FROM
						PostCategoryLookup as PostCategoryLookup
						JOIN PostCategoryLookup.CategoryRef as Category
						JOIN PostCategoryLookup.PostRef as Post
						WHERE
						PostCategoryLookup.PostRef.PostId = #thisPostId#
						AND PostCategoryLookup.PostCategoryLookupId = #thisPostCategoryId#
						AND Post.BlogRef.BlogId = #thisBlogId# ");
				}
				if (application.oracleEmptyText ?: false) { getPostCategory = application.emptyTextObj.fix(getPostCategory); }
				// Test query
				// SELECT
				// 	PostCategoryLookup.PostCategoryLookupId,
				// 	Category.ParentCategoryRef,
				// 	Category.CategorySubLevel,
				// 	Category.Category
				// FROM        PostCategoryLookup INNER JOIN
				// 	  Category ON PostCategoryLookup.CategoryRef = Category.CategoryId
				// WHERE PostCategoryLookup.PostRef = 4153
			} else {
				// Set the getPostCategory to null in order to insert a new record.
				getPostCategory = [];
			}
			if (debug) {
				writeDump(var=getPostCategory);
				writeOutput("<br/>");
			}
			// ********************************************************************************************************
			// 		If the record is not found, insert it into the PostCategoryLookup table. Otherwise leave the current record intact
			// *********************************************************************************************************
			if (arrayLen(getPostCategory) eq 0) {
				if (debug) {
					writeOutput("Inserting new category ");
					writeOutput("i:#i#");
					writeOutput("<br/><br/>");
				}
				// Load the entities that will be used to populate the PostCategoryLookup entity
				PostDbObj = entityLoadByPK("Post", postId);
				// ********************************************************************************************************
				//
				// 	Update the ParentCategoryRef into the category table
				// *********************************************************************************************************
				transaction {
					// Get a reference to the category entity
					CategoryDbObj = entityLoadByPK("Category", i);
					// Update the parentCategoryRef...
					CategoryDbObj.setParentCategoryRef(parentCategoryId);
					// And save the entity
					EntitySave(CategoryDbObj);
				}
				// ********************************************************************************************************
				// 	Now, create a new post lookup entity
				// *********************************************************************************************************
				transaction {
					PostCategoryLookupDbObj = entityNew("PostCategoryLookup");
					PostCategoryLookupDbObj.setPostRef(PostDbObj);
					PostCategoryLookupDbObj.setCategoryRef(CategoryDbObj);
					CategoryDbObj.setCategorySubLevel(categoryListCounter);
					PostCategoryLookupDbObj.setDate(variables.blog.blogNow());
					// Save it
					EntitySave(PostCategoryLookupDbObj);
				}
				// ********************************************************************************************************
				// 		Update the category and PostCategoryLookup tables.
				// *********************************************************************************************************
			} else {
				if (debug) {
					writeOutput("Updating record. i:#i# getPostCategory[1][""Category""]:#getPostCategory[1]["Category"]# PostCategoryLookupId:#getPostCategory[1]["PostCategoryLookupId"]#");
					writeOutput("<br/><br/>");
				}
				// Update the ParentCategoryRef and SubLevel into the category table
				transaction {
					// Get a reference to the category entity
					CategoryDbObj = entityLoadByPK("Category", i);
					// Update the parentCategoryRef...
					CategoryDbObj.setParentCategoryRef(parentCategoryId);
					// Update the sublevel
					CategoryDbObj.setCategorySubLevel(categoryListCounter);
					// And save the entity
					EntitySave(CategoryDbObj);
				}
				// Update the existing post category lookup record. This needs to be done as the category order may have been changed
				transaction {
					PostCategoryLookupDbObj = entityLoadByPk("PostCategoryLookup", getPostCategory[1]["PostCategoryLookupId"]);
					PostCategoryLookupDbObj.setCategoryRef(CategoryDbObj);
					PostCategoryLookupDbObj.setDate(variables.blog.blogNow());
					// Save it
					EntitySave(PostCategoryLookupDbObj);
				}
			}
			// Increment our counter
			categoryListCounter = categoryListCounter + 1;
		}
		// flush the cache by deleting the cached post files
		variables.blog.flushGalaxieCache(type='post', postId='#arguments.postId#');
		return arguments.categoryIdList;
	}

	public void function removeCategory(required numeric postId, required numeric categoryid) output="false" hint="Deletes a relationshp between a post and a category." {
		// Load the post object
		PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Load the category object
		CategoryDbObj = entityLoad("Category", { CategoryUuid = arguments.categoryid }, "true" );
		// Delete the record in the lookup table.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" DELETE FROM PostCategoryLookup as PostCategoryLookup
				WHERE PostCategoryLookup.PostRef.PostId = #PostDbObj.getPostId()#
				AND PostCategoryLookup.CategoryRef.CategoryId = #CategoryDbObj.getCategoryId()# ");
		}
		// flush the cache by deleting the cached archives pods
		variables.blog.flushGalaxieCache(type='category');
	}

	public void function removeCategories(required numeric postId) output="false" hint="Remove all categories from an entry." {
		// Load the post object
		PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Delete the record in the lookup table.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" DELETE FROM PostCategoryLookup as PostCategoryLookup
				WHERE PostCategoryLookup.PostRef.PostId = #PostDbObj.getPostId()# ");
		}
		// flush the cache by deleting the cached archives pods
		variables.blog.flushGalaxieCache(type='category');
	}

	public void function deleteCategory(required uuid id) roles="admin,ManageCategories" output="false" hint="Deletes a category." {
		// Load the Category entity by the CategoryUuid
		CategoryDbObj = entityLoad("Category", { CategoryUuid = arguments.id }, "true" );
		// Delete this record
		EntityDelete(CategoryDbObj);
		// And delete the variable to ensure that the record is deleted from ORM memory.
		void = structDelete( variables, "CategoryDbObj" );
		// flush the cache by deleting the cached archives pods
		variables.blog.flushGalaxieCache(type='category');
	}

	// Used with the pages pod
	public array function getPagesByCategoryId(required string categoryId="" hint="Gets the pages by a given categoryId", string type="active" hint="Get 'active' pages, or 'all'") output="false" hint="Returns the pages from the post table" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Post.PostId as PostId,
				Post.IsPage as IsPage,
				Post.PostUuid as PostUuid,
				Post.PostAlias as PostAlias,
				Post.Title as Title,
				Post.DatePosted as DatePosted
				)
				FROM
				Post as Post INNER JOIN
				PostCategoryLookup as PostCategoryLookup ON Post.PostId = PostCategoryLookup.PostRef.PostId INNER JOIN
				Category as Category ON PostCategoryLookup.CategoryRef.CategoryId = Category.CategoryId
				WHERE        (Post.IsPage = true)
				AND (Category.CategoryId = ");
			cfqueryparam(value=arguments.categoryId, cfsqltype="integer");
			writeOutput(" ) ");
			if (arguments.type eq 'active') {
				writeOutput(" AND (Post.Released = ");
				cfqueryparam(value="1", cfsqltype="cf_sql_bit");
				writeOutput(" ) ");
			}
			writeOutput(" AND (Post.Remove = ");
			cfqueryparam(value="0", cfsqltype="cf_sql_bit");
			writeOutput(" )
				ORDER BY Post.Title ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public struct function saveCategoryAs(required struct actor, string parentCategoryId="0", required string category, string categoryAlias="") output="false" hint="Adds a category (2026-12-09: for any caller, with the acting user; see galaxieServiceShared.cfm). { success, errorMessage, categoryId, parentCategoryRef, category }." {
		var response = { "success": false, "errorMessage": "" };
		var errorMessage = "";
		var categoryId = 0;
		requireCapability(arguments.actor, "EditCategory,EditPost,EditPage,ReleasePost");
		if (not len(arguments.category)) { errorMessage &= "<li>Category is required</li>"; }
		// Checked under its parent category.
		if (arrayLen(getCategory(parentCategoryId = arguments.parentCategoryId, category = arguments.category))) {
			errorMessage &= "<li>Category already exists</li>";
		}
		if (len(arguments.categoryAlias) and arrayLen(getCategory(parentCategoryId = arguments.parentCategoryId, categoryAlias = arguments.categoryAlias))) {
			errorMessage &= "<li>Category Allias already exists</li>";
		}
		if (len(errorMessage)) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			return response;
		}
		categoryId = saveCategory(parentCategoryId = arguments.parentCategoryId, category = arguments.category, categoryAlias = arguments.categoryAlias);
		response[ "success" ] = true;
		response[ "categoryId" ] = categoryId;
		response[ "parentCategoryRef" ] = arguments.parentCategoryId;
		response[ "category" ] = arguments.category;
		return response;
	}

}
