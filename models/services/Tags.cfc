component displayName="Tags" output="true" hint="Tags and which posts have them. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.tags." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

	// //************************************************************************************************************
	// 		Tags
	// //**************************************************************************************************************

	public string function getTagList(required string listType hint="Either tagList, tagIdList, or tagAliasList. This is  used in the add category admin UI") output="false" hint="Returns a list of tag id's or names depending upon the listType argument." {
		// The alias makes Hibernate 6 (BoxLang) read Tag as the property, not the entity (2026-12-10).
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				t.TagId as TagId,
				t.TagName as Tag,
				
				t.TagDesc as TagDesc,
				t.TagAlias as TagAlias
				
				)
				FROM Tag t
				WHERE
				t.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arguments.listType eq 'tagIdList') {
			param name="local.tagIdList" default="";
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						tagIdList = tagIdList & Data[i]["TagId"] & ",";
					} else {
						tagIdList = tagIdList & Data[i]["TagId"];
					}
				}
			}
			// Return the list of id's
			return tagIdList;
		} else if (listType eq 'tagList') {
			param name="local.tagList" default="";
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						tagList = tagList & Data[i]["Tag"] & ",";
					} else {
						tagList = tagList & Data[i]["Tag"];
					}
				}
			}
			// Return the list of categories
			return tagList;
		} else if (arguments.listType eq 'tagAliasList') {
			param name="local.tagAliasList" default="";
			if (arrayLen(Data)) {
				// Loop through the array and get the roles
				cfloop(from="1", to=arrayLen(Data), index="i") {
					if (i lt arrayLen(Data)) {
						tagAliasList = tagAliasList & Data[i]["TagAlias"] & ",";
					} else {
						tagAliasList = tagAliasList & Data[i]["TagAlias"];
					}
				}
			}
			// Return the list of id's
			return tagAliasList;
		}
	}

	public array function getTag(string tagId="", string tagUuid="", string tag="", string tagAlias="") output="false" hint="Returns an array containing the tag name and alias for a specific blog entry. This is used in coreLogic.cfm, blogContentHtml.cfm, adminInterface.cfm, parsesses.cfm and xmlpc.cfm along with other places." {
		// All of the types are strings as empty strings are passed in
		var Data = "[]";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagName as Tag,
				Tag.TagName as TagDesc,
				Tag.TagAlias as TagAlias,
				Tag.TagUuid as TagUuid
				)
				FROM Tag as Tag
				WHERE 0=0 ");
			if (len(arguments.tagId)) {
				writeOutput(" AND TagId = ");
				cfqueryparam(value=arguments.tagId, cfsqltype="cf_sql_integer");
			}
			if (len(arguments.tagUuid)) {
				writeOutput(" AND TagUuid = ");
				cfqueryparam(value=arguments.tagUuid, cfsqltype="cf_sql_varchar", maxlength="75");
			}
			if (len(arguments.tag)) {
				writeOutput(" AND Tag.TagName = ");
				cfqueryparam(value=arguments.tag, cfsqltype="cf_sql_varchar", maxlength="125");
			}
			if (len(arguments.tagAlias)) {
				writeOutput(" AND TagAlias = ");
				cfqueryparam(value=arguments.tagAlias, cfsqltype="cf_sql_varchar", maxlength="75");
			}
			writeOutput(" AND Tag.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getTags() output="false" hint="Returns a query containing all of the tags as well as their count for a specified blog. This is uses in the search.cfm, searchResults.cfm, ProxyController.cfc, adminInterface.cfm and blogContentHtml.cfm templates" {
		var getTags = [];
		var getTotal = "";
		cfquery(name="getTags", dbtype="hql") {
			writeOutput(" SELECT DISTINCT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.TagName as Tag,
				Tag.TagAlias as TagAlias,
				'' as PostCount
				)
				FROM
				Tag as Tag
				WHERE
				0=0
				AND Tag.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
				ORDER BY Tag.TagName ");
		}
		if (application.oracleEmptyText ?: false) { getTags = application.emptyTextObj.fix(getTags); }
		// cfdump var="#getCategories#"
		// Get the post count for every tag in a single query instead of running one query per tag in a loop. Same N+1 pattern (and same fix) as variables.blog.categories.getCategories()/variables.blog.categories.getCategoriesForGrid() above - this is called from blogContentHtml.cfm on essentially every post view, so the per-tag queries contributed to the same production SQL Server deadlocks under concurrent traffic.
		if (arrayLen(getTags)) {
			cfquery(name="getAllTagPostCounts", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Tag.TagId as TagId,
					count(Post.PostId) as PostCount
					)
					FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
					WHERE
					Post.Released = true
					AND Post.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" AND Post.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					AND Tag.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					#variables.blog.shownLanguagesHql()#
					GROUP BY
					Tag.TagId ");
			}
			if (application.oracleEmptyText ?: false) { getAllTagPostCounts = application.emptyTextObj.fix(getAllTagPostCounts); }
			// Build a TagId -> PostCount lookup so every tag can be populated in a single pass.
			postCountByTagId = structNew();
			cfloop(from="1", to=arrayLen(getAllTagPostCounts), index="i") {
				postCountByTagId[getAllTagPostCounts[i]["TagId"]] = getAllTagPostCounts[i]["PostCount"];
			}
			cfloop(from="1", to=arrayLen(getTags), index="i") {
				tagId = getTags[i]["TagId"];
				// Set the post count
				if (structKeyExists(postCountByTagId, tagId) and isNumeric(postCountByTagId[tagId])) {
					postCount = postCountByTagId[tagId];
				} else {
					postCount = 0;
				}
				// postCount: cfoutput#postCount#cfoutput
				// Modify the array values and add the post count
				getTags[i]["PostCount"] = postCount;
			}
		}
		// cfif arrayLen(getTags)
		return getTags;
	}

	public array function getTagsForGrid(string tag="", string alias="", string date="") output="false" hint="Returns a query containing all of the tags as well as their count for a specified blog. This is used in ProxyController.cfc and the tags grid" {
		var getTags = [];
		var getTotal = "";
		// Note: caching may no longer be necessary here as the new ORM logic should fix some of the performance issues of the original ad-hoc BlogCfc query.
		if (structKeyExists(variables, "tagCache") and arguments.usecache) {
			return variables.tagCache;
		}
		cfquery(name="getTags", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.TagName as Tag,
				Tag.TagAlias as TagAlias,
				
				'' as PostCount,
				Tag.Date as Date
				)
				FROM
				Tag as Tag
				WHERE
				0=0 ");
			if (arguments.tag neq '') {
				writeOutput(" AND Tag.TagName LIKE ");
				cfqueryparam(value="%#arguments.tag#%");
			}
			if (arguments.alias neq '') {
				writeOutput(" AND Tag.TagAlias LIKE ");
				cfqueryparam(value="%#arguments.alias#%");
			}
			if (arguments.date neq '') {
				// The date as text (2026-12-27): a date compared with LIKE failed on every engine ("cannot be converted to a date").
				writeOutput(" AND cast(Tag.Date as string) LIKE ");
				cfqueryparam(value="%#arguments.date#%");
			}
			writeOutput(" AND Tag.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
			writeOutput(" ORDER BY Tag.TagName ");
		}
		if (application.oracleEmptyText ?: false) { getTags = application.emptyTextObj.fix(getTags); }
		// cfdump var="#getCategories#"
		// Get the post count for every tag in a single query instead of running one query per tag in a loop (see getTags() above - identical N+1 pattern, fixed the same way, for the same production-deadlock reason).
		if (arrayLen(getTags)) {
			cfquery(name="getAllTagPostCounts", dbtype="hql") {
				writeOutput(" SELECT new Map (
					Tag.TagId as TagId,
					count(Post.PostId) as PostCount
					)
					FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
					WHERE
					Post.Released = true
					AND Post.Remove = ");
				cfqueryparam(value="0", cfsqltype="cf_sql_bit");
				writeOutput(" AND Tag.BlogRef.BlogId = #application.BlogDbObj.getBlogId()#
					#variables.blog.shownLanguagesHql()#
					GROUP BY
					Tag.TagId ");
			}
			if (application.oracleEmptyText ?: false) { getAllTagPostCounts = application.emptyTextObj.fix(getAllTagPostCounts); }
			// Build a TagId -> PostCount lookup so every tag can be populated in a single pass.
			postCountByTagId = structNew();
			cfloop(from="1", to=arrayLen(getAllTagPostCounts), index="i") {
				postCountByTagId[getAllTagPostCounts[i]["TagId"]] = getAllTagPostCounts[i]["PostCount"];
			}
			cfloop(from="1", to=arrayLen(getTags), index="i") {
				tagId = getTags[i]["TagId"];
				// Set the post count
				if (structKeyExists(postCountByTagId, tagId)) {
					postCount = postCountByTagId[tagId];
				} else {
					postCount = 0;
				}
				// postCount: cfoutput#postCount#cfoutput
				// Modify the array values and add the post count
				getTags[i]["PostCount"] = postCount;
			}
		}
		// cfif arrayLen(getTags)
		return getTags;
	}

	public array function getTagsForPost(required numeric postId) output="false" hint="Returns a array containing all of the categories for a specific blog entry. Used in the adminInterface.cfm template" {
		var Data = "[]";
		if (not variables.blog.posts.postExists(arguments.postId)) {
			variables.utils.throw("'#arguments.postId#' does not exist.");
		}
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.TagName as Tag
				)
				FROM
				PostTagLookup as PostTagLookup,
				Tag as Tag
				WHERE
				PostTagLookup.TagRef.TagId = Tag.TagId
				AND PostTagLookup.PostRef.PostId = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	public array function getTagsByPostId(required numeric postId) output="false" hint="Returns the tags for a given post id. Used in the blogContentHtml.cfm and Blog.cfc templates" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		// Get the categories.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.TagName as Tag
				)
				FROM
				PostTagLookup as PostTagLookup,
				Tag as Tag
				WHERE
				PostTagLookup.TagRef.TagId = Tag.TagId ");
			writeOutput(" AND PostTagLookup.PostRef.PostId = #arguments.postId# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		return Data;
	}

	private boolean function tagExists(uuid id, string name) output="false" hint="Returns true or false if an entry exists. Used in this cfc and ProxyController.cfc to verify that the category does not exist." {
		var checkC = "";
		// must pass either ID or name, but not obth
		if ((not isDefined("arguments.id") and not isDefined("arguments.name")) or (isDefined("arguments.id") and isDefined("arguments.name"))) {
			variables.utils.throw("tagExists method must be passed id or name, but not both.");
		}
		// The alias makes Hibernate 6 (BoxLang) read Tag as the property, not the entity (2026-12-10).
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT
				t.TagId
				FROM Tag t
				WHERE 0=0 ");
			if (isDefined("arguments.id")) {
				writeOutput(" AND TagUuid = ");
				cfqueryparam(value=arguments.id, cfsqltype="cf_sql_varchar", maxlength="35");
			}
			if (isDefined("arguments.name")) {
				writeOutput(" AND t.TagName = ");
				cfqueryparam(value=arguments.name, cfsqltype="cf_sql_varchar", maxlength="100");
			}
			writeOutput(" AND t.BlogRef.BlogId = #application.BlogDbObj.getBlogId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data)) {
			TagFound = true;
		} else {
			TagFound = false;
		}
		return TagFound;
	}

	private boolean function postTagExists(required numeric postId, string tag="", numeric tagId="", any tagUuid="") output="false" hint="Returns true or false if the relationship between a post and a tag exists. Used to determine whether to insert records into the PostTagLookup table in order to prevent duplicate records." {
		// Either the tag, tagId or the tagUuid must be sent in
		// Load the tag object by the tagId
		if (len(arguments.tagId) and isNumeric(tagId)) {
			TagRefObj = entityLoadByPK("Tag", arguments.tagId);
		} else if (len(arguments.tag)) {
			// Load the tag object by the tag
			TagRefObj = entityLoad("Tag", { TagName = arguments.tag }, "true" );
		} else if (len(arguments.tagUuid)) {
			// Load the tag object with the tag UUID
			TagRefObj = entityLoad("Tag", { TagUuid = arguments.tagUuid }, "true" );
		}
		// Get the Post Id
		PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		if (isDefined("TagRefObj") and isDefined("PostRefObj")) {
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map(
					PostTagLookupId as PostTagLookupId
					)
					FROM PostTagLookup as PostTagLookup
					WHERE 0=0
					AND PostTagLookup.TagRef.TagId = #TagRefObj.getTagId()#
					AND PostTagLookup.PostRef.PostId = #arguments.postId# ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			if (arrayLen(Data)) {
				postTagExists = true;
			} else {
				postTagExists = false;
			}
		} else {
			postTagExists = false;
		}
		return postTagExists;
	}

	public numeric function assignTag(required numeric postId, string tag="", numeric tagId="", any tagUuid="") output="false" hint="Assigns postId to a Tag" {
		// Either the Tag, TagId or the TagUuid must be sent in
		var Data = "";
		// Load the Tag object by the TagId
		if (len(arguments.tagId) and isNumeric(tagId)) {
			TagRefObj = entityLoadByPK("Tag", arguments.TagId);
		} else if (len(arguments.tag)) {
			// Load the tag object by the tag
			TagRefObj = entityLoad("Tag", { TagName = arguments.tag }, "true" );
		} else if (len(arguments.tagUuid)) {
			// Load the tag object with the tag UUID
			TagRefObj = entityLoad("Tag", { TagUuid = arguments.tagUuid }, "true" );
		}
		// Get the Post Id
		PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Are both of our objects defined? The entityLoad function will only create an object if the filters match existing records.
		if (isDefined("TagRefObj") and isDefined("PostRefObj")) {
			// See if the relationship exists. Note: HQL does not like when the primary keys are in a cfqueryparam tag. Sigh. I think that this is OK here.
			cfquery(name="Data", dbtype="hql") {
				writeOutput(" SELECT new Map(
					PostTagLookupId as PostTagLookupId
					)
					FROM PostTagLookup as PostTagLookup
					WHERE 0=0
					AND PostTagLookup.TagRef.TagId = #TagRefObj.getTagId()#
					AND PostTagLookup.PostRef.PostId = #arguments.postId# ");
			}
			if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
			if (arrayLen(Data)) {
				return Data[1]["PostTagLookupId"];
			} else {
				// cfif arrayLen(Data)
				// Load the entity.
				PostTagObj = entityNew("PostTagLookup");
				// Use the entity objects to set the data.
				PostTagObj.setTagRef(TagRefObj);
				PostTagObj.setPostRef(PostRefObj);
				PostTagObj.setDate(variables.blog.blogNow());
				// Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved.
				EntitySave(PostTagObj);
				// Return the TagId
				return PostTagObj.getPostTagLookupId();
			}
			// cfif arrayLen(Data)
		} else {
			// cfif isDefined("TagRefObj") and isDefined("PostRefObj")
			// Return a zero indicating that something went wrong. The Tag or post does not exist.
			return 0;
		}
		// cfif isDefined("TagRefObj") and isDefined("PostRefObj")
		// There is nothing to flush, tags don't have a pod as yet.
	}

	public void function assignTags(required numeric postId, required string tagids) output="false" hint="Assigns a postId to multiple categories" {
		var i=0;
		// Loop through categories
		cfloop(index="i", from="1", to=listLen(arguments.tagids)) {
			assignTag(postId=arguments.postId,tagUuid=listGetAt(tagids,i));
		}
		// Tags don't have a pod, there is nothing to flush in the cache
	}

	public uuid function addTag(required string name, string alias) roles="admin,AddTag,ManageTag" output="false" hint="Adds a tag." {
		var checkC = "";
		var uuid = createUUID();
		if (tagExists(name="#arguments.name#")) {
			variables.utils.throw("#arguments.name# already exists as a tag.");
		}
		// Create the alias if it was not sent
		if (not len(arguments.alias)) {
			// If the alias was not sent, create a new SES friendly alias using the tag
			arguments.alias = application.blog.makeAlias(arguments.tag);
		}
		transaction {
			// Load the blog table and get the first record (there only should be one record). This will pass back an object with the value of the blogId.
			BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId());
			// Load the entity.
			TagDbObj = entityNew("Tag");
			// Use the entity objects to set the data.
			TagDbObj.setBlogRef(blogRef);
			TagDbObj.setTagUuid(uuid);
			TagDbObj.setTagAlias(arguments.alias);
			TagDbObj.setTagName(arguments.name);
			TagDbObj.setDate(variables.blog.blogNow());
			// Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved.
			EntitySave(TagDbObj);
		}
		// Tags don't have a pod, there is nothing to flush in the cache
		return id;
	}

	public numeric function saveTag(any tagId="", any tagUuid="" hint="Used when importing data from previous versions of BlogCfc", required string tag, string tagAlias="") output="false" hint="Saves a tag." {
		// Pass in the tagId if you want to update the record. The tag is always required.
		// Create the alias
		if (not len(arguments.tagAlias)) {
			// If the alias was not sent, create a new SES friendly alias using the tag
			newAlias = variables.blog.makeTermAddress("tag", arguments.tag);
		} else {
			// Check to see if the alias is formatted properly.
			if (reFind("[^[:alnum:] -]", arguments.tagAlias)) {
				// The alias contains something other than letters, numbers, spaces, or hyphens. Create a new alias using the tag and continue.
				// Create a new SES friendly alias using the tag
				newAlias = variables.blog.makeTermAddress("tag", arguments.tag);
			} else {
				// Use the provided alias
				newAlias = arguments.tagAlias;
			}
		}
		// See if the record exists
		local.getTag = this.getTag(tag=arguments.tag);
		if (arrayLen(getTag) and isNumeric(getTag[1]["TagId"])) {
			// Set the TagId
			arguments.tagId = getTag[1]["TagId"];
		}
		// Insert or update the record.
		if (len(arguments.tagId)) {
			transaction {
				// Update the record.
				cfquery(name="Data", dbtype="hql") {
					writeOutput(" UPDATE Tag
						SET ");
					if (len(arguments.tagUuid)) {
						writeOutput(" TagUuid = ");
						cfqueryparam(value=arguments.tagUuid, cfsqltype="cf_sql_varchar", maxlength="75");
						writeOutput(" , ");
					}
					if (len(arguments.tagAlias)) {
						writeOutput(" TagAlias = ");
						cfqueryparam(value=arguments.tagAlias, cfsqltype="cf_sql_varchar", maxlength="75");
						writeOutput(" , ");
					}
					writeOutput(" TagName = ");
					cfqueryparam(value=arguments.tag, cfsqltype="cf_sql_varchar", maxlength="50");
					writeOutput(" WHERE 0=0
						AND TagId = ");
					cfqueryparam(value=arguments.tagId, cfsqltype="cf_sql_integer");
				}
			}
			return arguments.tagId;
		} else {
			// cfif len(arguments.tagId)
			// Insert the record
			if (len(arguments.tagUuid)) {
				tagUuid = arguments.tagUuid;
			} else {
				tagUuid = createUUID();
			}
			transaction {
				// Create a new tag entity
				TagDbObj = entityNew("Tag");
				TagDbObj.setTagUuid(TagUuid);
				TagDbObj.setTagName(arguments.tag);
				TagDbObj.setTagAlias(newAlias);
				TagDbObj.setDate(variables.blog.blogNow());
				// The blog's row loaded in this request (2026-12-28): BoxLang can't save with the one that the application keeps.
				TagDbObj.setBlogRef(entityLoadByPK("Blog", application.BlogDbObj.getBlogId()));
				// Save it
				EntitySave(TagDbObj);
			}
			// A name without letters or digits of ours (Chinese, Russian): tag-<id>, now that it has an id.
			if (not len(newAlias)) {
				transaction {
					TagDbObj.setTagAlias(variables.blog.makeTermAddress("tag", arguments.tag, TagDbObj.getTagId()));
					EntitySave(TagDbObj);
				}
			}
			// Return the new Id
			return TagDbObj.getTagId();
		}
		// cfif len(arguments.tag)
		// Tags don't have a pod, there is nothing to flush in the cache
	}

	public string function savePostTags(required any postId="", required string tagIdList) output="false" hint="Attaches a list of categories to a given post." {
		// Pass in the tagId if you want to update the record. The tag is always required.
		// Paramaterize the arguments since these are entities and can't use cfqueryparam.
		param name="local.thisPostId" default=arguments.postId type="integer" maxlength="9";
		param name="local.thisTagIdList" default=arguments.tagIdList type="string" maxlength="35";
		param name="local.thisBlogId" default=application.BlogDbObj.getBlogId() type="integer" maxlength="9";
		// Debugging carriage
		debug = 0;
		// ********************************************************************************************************
		// 	Delete categories that are no longer used
		// *********************************************************************************************************
		// Note: 'PostTagLookup.TagRef as TagId' alone brings back the entire Tag entity object.
		cfquery(name="getTagsNotInList", dbtype="hql") {
			writeOutput(" SELECT new Map (
				PostTagLookup.TagRef.TagId as TagId
				)
				FROM
				PostTagLookup as PostTagLookup
				JOIN PostTagLookup.TagRef as Tag
				JOIN PostTagLookup.PostRef as Post
				WHERE
				PostTagLookup.PostRef.PostId = #thisPostId#
				AND PostTagLookup.TagRef.TagId NOT IN (#thisTagIdList#)
				AND Post.BlogRef.BlogId = #thisBlogId# ");
		}
		if (application.oracleEmptyText ?: false) { getTagsNotInList = application.emptyTextObj.fix(getTagsNotInList); }
		// Loop through the recordset and delete these records in the PostTagLookup table. Unfortunately there is no clean way that I know of to get a value list from an Orm query, so we will do this one by one.
		if (arrayLen(getTagsNotInList)) {
			cfloop(from="1", to=arrayLen(getTagsNotInList), index="i") {
				tagId = getTagsNotInList[i]["TagId"];
				if (debug) {
					writeDump(var=tagId);
				}
				// 2026-09-30: sibling of the variables.blog.categories.savePostCategories() bug fixed the same day (see
				// [[savepostcategories-global-delete-bug-2026-09-30]]) - this DELETE was missing the same PostRef
				// scope the SELECT above it already has, so saving any post that dropped a tag wiped that tag off
				// every post site-wide that had ever been tagged with it, not just this one.
				cfquery(name="deleteExcessTags", dbtype="hql") {
					writeOutput(" DELETE
						FROM
						PostTagLookup as PostTagLookup
						WHERE
						PostTagLookup.PostRef.PostId = #thisPostId#
						AND PostTagLookup.TagRef.TagId = #tagId# ");
				}
			}
		}
		// ********************************************************************************************************
		// 	Determine whether to insert the record
		// *********************************************************************************************************
		// Loop through the new tag id list
		cfloop(list=tagIdList, index="i") {
			if (debug) {
				writeOutput("i: #i#");
				writeOutput("<br/>");
			}
			// Reset the getPostTag array prior to making a new query
			getPostTag = [];
			// Determine if this is record is already in the PostTagLookup table.
			// Note: 'PostTagLookup.TagRef as TagId' alone brings back the entire tag entity object.
			cfquery(name="getPostTag", dbtype="hql") {
				writeOutput(" SELECT new Map (
					PostTagLookup.TagRef.TagId as TagId
					)
					FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
					WHERE
					PostTagLookup.PostRef.PostId = #thisPostId#
					AND PostTagLookup.TagRef.TagId = #i#
					AND Post.BlogRef.BlogId = #thisBlogId# ");
			}
			if (application.oracleEmptyText ?: false) { getPostTag = application.emptyTextObj.fix(getPostTag); }
			if (debug) {
				writeDump(var=getPostTag);
			}
			// If the record is not found, insert it. Otherwise leave the current record intact.
			if (arrayLen(getPostTag) eq 0) {
				if (debug) {
					writeOutput("Insert tagId: ");
					writeOutput("#i#");
				}
				// Load the entities that will be used to populate the PostTagLookup entity
				PostDbObj = entityLoadByPK("Post", postId);
				TagDbObj = entityLoadByPK("Tag", i);
				// Create a new post lookup entity
				PostTagLookupDbObj = entityNew("PostTagLookup");
				PostTagLookupDbObj.setPostRef(PostDbObj);
				PostTagLookupDbObj.setTagRef(TagDbObj);
				PostTagLookupDbObj.setDate(variables.blog.blogNow());
				// Save it
				writeOutput("
				<");
				EntitySave(PostTagLookupDbObj);
			}
		}
		// Tags don't have a pod, there is nothing to flush in the cache
		return arguments.tagIdList;
	}

	public void function removeTag(required numeric postId, required numeric tagId) output="false" hint="Deletes a relationshp between a post and a tag." {
		// Load the post object
		PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Load the tag object
		TagDbObj = entityLoad("Tag", { TagUuid = arguments.tagId }, "true" );
		// Delete the record in the lookup table.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" DELETE FROM PostTagLookup as PostTagLookup
				WHERE PostTagLookup.PostRef.PostId = #PostDbObj.getPostId()#
				AND PostTagLookup.TagRef.TagId = #TagDbObj.getTagId()# ");
		}
		// Tags don't have a pod, there is nothing to flush in the cache
	}

	public void function removeTags(required numeric postId) output="false" hint="Remove all tags from an entry." {
		// Load the post object
		PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
		// Delete the record in the lookup table.
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" DELETE FROM PostTagLookup as PostTagLookup
				WHERE PostTagLookup.PostRef.PostId = #PostDbObj.getPostId()# ");
		}
		// Tags don't have a pod, there is nothing to flush in the cache
	}

	public void function deleteTag(required uuid id) roles="admin,ManageTags" output="false" hint="Deletes a tag." {
		// Load the tag entity by the TagUuid
		TagDbObj = entityLoad("Tag", { TagUuid = arguments.id }, "true" );
		// Delete this record
		EntityDelete(TagDbObj);
		// And delete the variable to ensure that the record is deleted from ORM memory.
		void = structDelete( variables, "TagDbObj" );
		// Tags don't have a pod, there is nothing to flush in the cache
	}

	public struct function saveTagAs(required struct actor, required string tag, string tagAlias="") output="false" hint="Adds a tag (2026-12-09: for any caller, with the acting user; see galaxieServiceShared.cfm). { success, tagId, tag } and errorMessage when it wasn't added." {
		var response = { "success": false, "tagId": "", "tag": "" };
		var errorMessage = "";
		var tagId = 0;
		requireCapability(arguments.actor, "EditCategory,EditPost,EditPage,ReleasePost");
		if (not len(arguments.tag)) { errorMessage &= "<li>Tag is required</li>"; }
		if (arrayLen(getTag(tag = arguments.tag))) { errorMessage &= "<li>Tag already exists</li>"; }
		if (len(arguments.tagAlias) and arrayLen(getTag(tagAlias = arguments.tagAlias))) { errorMessage &= "<li>Tag Alias already exists</li>"; }
		if (len(errorMessage)) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			return response;
		}
		tagId = saveTag(tag = arguments.tag, tagAlias = arguments.tagAlias);
		response[ "success" ] = true;
		response[ "tagId" ] = tagId;
		response[ "tag" ] = arguments.tag;
		return response;
	}

}
