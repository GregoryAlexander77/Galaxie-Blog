<cfcomponent displayName="Tags" extends="GalaxieService" output="true" hint="Tags and which posts have them. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.tags.">

			
	<!--- //************************************************************************************************************
			Tags
	//**************************************************************************************************************--->
		
	<cffunction name="getTagList" access="public" returnType="string" output="false" 
			hint="Returns a list of tag id's or names depending upon the listType argument.">
		<cfargument name="listType" type="string" required="true" hint="Either tagList, tagIdList, or tagAliasList. This is  used in the add category admin UI">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.Tag as Tag, 

				Tag.TagDesc as TagDesc, 
				Tag.TagAlias as TagAlias
				
			)
			FROM Tag
			WHERE 
				BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfif arguments.listType eq 'tagIdList'>
			<cfparam name="local.tagIdList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset tagIdList = tagIdList & Data[i]["TagId"] & ",">
					<cfelse>
						<cfset tagIdList = tagIdList & Data[i]["TagId"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn tagIdList>
				
		<cfelseif listType eq 'tagList'>
			<cfparam name="local.tagList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset tagList = tagList & Data[i]["Tag"] & ",">
					<cfelse>
						<cfset tagList = tagList & Data[i]["Tag"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of categories --->
			<cfreturn tagList>
				
		<cfelseif arguments.listType eq 'tagAliasList'>
			<cfparam name="local.tagAliasList" default="">
			<cfif arrayLen(Data)>
				<!--- Loop through the array and get the roles --->
				<cfloop from="1" to="#arrayLen(Data)#" index="i">
					<cfif i lt arrayLen(Data)>
						<cfset tagAliasList = tagAliasList & Data[i]["TagAlias"] & ",">
					<cfelse>
						<cfset tagAliasList = tagAliasList & Data[i]["TagAlias"]>
					</cfif>
				</cfloop>
			</cfif> 
			<!--- Return the list of id's --->
			<cfreturn tagAliasList>
		</cfif>
						
	</cffunction>

	<cffunction name="getTag" access="public" returnType="array" output="false" 
			hint="Returns an array containing the tag name and alias for a specific blog entry. This is used in coreLogic.cfm, blogContentHtml.cfm, adminInterface.cfm, parsesses.cfm and xmlpc.cfm along with other places.">
		<!--- All of the types are strings as empty strings are passed in --->
		<cfargument name="tagId" type="string" default="" required="false">
		<cfargument name="tagUuid" type="string" default="" required="false">
		<cfargument name="tag" type="string" default="" required="false">
		<cfargument name="tagAlias" type="string" default="" required="false">
		<cfset var Data = "[]">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.Tag as Tag, 
				Tag.Tag as TagDesc, 
				Tag.TagAlias as TagAlias,
				Tag.TagUuid as TagUuid
			)
			FROM Tag as Tag
			WHERE 0=0
			<cfif len(arguments.tagId)>
				AND TagId = <cfqueryparam value="#arguments.tagId#" cfsqltype="cf_sql_integer">
			</cfif>
			<cfif len(arguments.tagUuid)>
				AND TagUuid = <cfqueryparam value="#arguments.tagUuid#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
			<cfif len(arguments.tag)>
				AND Tag.Tag = <cfqueryparam value="#arguments.tag#" cfsqltype="cf_sql_varchar" maxlength="125">
			</cfif>
			<cfif len(arguments.tagAlias)>
				AND TagAlias = <cfqueryparam value="#arguments.tagAlias#" cfsqltype="cf_sql_varchar" maxlength="75">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
		
		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getTags" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the tags as well as their count for a specified blog. This is uses in the search.cfm, searchResults.cfm, ProxyController.cfc, adminInterface.cfm and blogContentHtml.cfm templates">
		<cfset var getTags = []>
		<cfset var getTotal = "">

		<cfquery name="getTags" dbtype="hql">
			SELECT DISTINCT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.Tag as Tag,
				Tag.TagAlias as TagAlias,
				'' as PostCount
			)
			FROM  
				Tag as Tag
			WHERE 
				0=0
				AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#	
			ORDER BY Tag
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every tag in a single query instead of running one query per tag in a loop. Same N+1 pattern (and same fix) as variables.blog.categories.getCategories()/variables.blog.categories.getCategoriesForGrid() above - this is called from blogContentHtml.cfm on essentially every post view, so the per-tag queries contributed to the same production SQL Server deadlocks under concurrent traffic. --->
		<cfif arrayLen(getTags)>

			<cfquery name="getAllTagPostCounts" dbtype="hql">
				SELECT new Map (
					Tag.TagId as TagId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND Post.BlogRef = #application.BlogDbObj.getBlogId()#
					AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Tag.TagId
			</cfquery>

			<!--- Build a TagId -> PostCount lookup so every tag can be populated in a single pass. --->
			<cfset postCountByTagId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllTagPostCounts)#" index="i">
				<cfset postCountByTagId[getAllTagPostCounts[i]["TagId"]] = getAllTagPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getTags)#" index="i">

				<cfset tagId = getTags[i]["TagId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByTagId, tagId) and isNumeric(postCountByTagId[tagId])>
					<cfset postCount = postCountByTagId[tagId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>
				<!--- postCount: <cfoutput>#postCount#</cfoutput> --->

				<!--- Modify the array values and add the post count --->
				<cfset getTags[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getTags)>--->

		<cfreturn getTags>
		
	</cffunction>
			
	<cffunction name="getTagsForGrid" access="public" returnType="array" output="false" 
			hint="Returns a query containing all of the tags as well as their count for a specified blog. This is used in ProxyController.cfc and the tags grid">
		<cfargument name="tag" type="string" required="false" default="">
		<cfargument name="alias" type="string" required="false" default="">
		<cfargument name="date" type="string" required="false" default="">
			
		<cfset var getTags = []>
		<cfset var getTotal = "">

		<!--- Note: caching may no longer be necessary here as the new ORM logic should fix some of the performance issues of the original ad-hoc BlogCfc query. --->
		<cfif structKeyExists(variables, "tagCache") and arguments.usecache>
			<cfreturn variables.tagCache>
		</cfif>

		<cfquery name="getTags" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid,
				Tag.Tag as Tag,
				Tag.TagAlias as TagAlias,

				'' as PostCount,
				Tag.Date as Date
			)
			FROM  
				Tag as Tag
			WHERE 
				0=0
			<cfif arguments.tag neq ''>
				AND Tag.Tag LIKE <cfqueryparam value="%#arguments.tag#%">
			</cfif>
			<cfif arguments.alias neq ''>
				AND Tag.TagAlias LIKE <cfqueryparam value="%#arguments.alias#%">
			</cfif>
			<cfif arguments.date neq ''>
				AND Tag.Date LIKE <cfqueryparam value="%#arguments.date#%">
			</cfif>
				AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#
			<!--- In name order (11-02): there was no order, so the Tags grid showed them as the database returned them. --->
			ORDER BY Tag.Tag
		</cfquery>
		<!---<cfdump var="#getCategories#">--->

		<!--- Get the post count for every tag in a single query instead of running one query per tag in a loop (see getTags() above - identical N+1 pattern, fixed the same way, for the same production-deadlock reason). --->
		<cfif arrayLen(getTags)>

			<cfquery name="getAllTagPostCounts" dbtype="hql">
				SELECT new Map (
					Tag.TagId as TagId,
					count(Post.PostId) as PostCount
				)
				FROM
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
				WHERE
					Released = 1
					AND Post.Remove = <cfqueryparam value="0" cfsqltype="cf_sql_bit">
					AND Tag.BlogRef = #application.BlogDbObj.getBlogId()#
				GROUP BY
					Tag.TagId
			</cfquery>

			<!--- Build a TagId -> PostCount lookup so every tag can be populated in a single pass. --->
			<cfset postCountByTagId = structNew()>
			<cfloop from="1" to="#arrayLen(getAllTagPostCounts)#" index="i">
				<cfset postCountByTagId[getAllTagPostCounts[i]["TagId"]] = getAllTagPostCounts[i]["PostCount"]>
			</cfloop>

			<cfloop from="1" to="#arrayLen(getTags)#" index="i">

				<cfset tagId = getTags[i]["TagId"]>

				<!--- Set the post count --->
				<cfif structKeyExists(postCountByTagId, tagId)>
					<cfset postCount = postCountByTagId[tagId]>
				<cfelse>
					<cfset postCount = 0>
				</cfif>
				<!--- postCount: <cfoutput>#postCount#</cfoutput> --->

				<!--- Modify the array values and add the post count --->
				<cfset getTags[i]["PostCount"] = postCount>
			</cfloop>
		</cfif><!---<cfif arrayLen(getTags)>--->
		
		<cfreturn getTags>
		
	</cffunction>

	<cffunction name="getTagsForPost" access="public" returnType="array" output="false" 
			hint="Returns a array containing all of the categories for a specific blog entry. Used in the adminInterface.cfm template">
		<cfargument name="postId" type="numeric" required="true">
		<cfset var Data = "[]">

		<cfif not variables.blog.posts.postExists(arguments.postId)>
			<cfset variables.utils.throw("'#arguments.postId#' does not exist.")>
		</cfif>		

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid, 
				Tag.Tag as Tag
			)
			FROM 
				PostTagLookup as PostTagLookup,
				Tag as Tag
			WHERE 
				PostTagLookup.TagRef = Tag.TagId
				AND PostTagLookup.PostRef = #arguments.postId#		
		</cfquery>

		<cfreturn Data>

	</cffunction>
			
	<cffunction name="getTagsByPostId" access="public" returntype="array" output="false"
		hint="Returns the tags for a given post id. Used in the blogContentHtml.cfm and Blog.cfc templates">	
		<cfargument name="postId" type="numeric" required="true">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
			
		<!--- Get the categories. --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Tag.TagId as TagId,
				Tag.TagUuid as TagUuid, 
				Tag.Tag as Tag
			)
			FROM 
				PostTagLookup as PostTagLookup,
				Tag as Tag
			WHERE 
				PostTagLookup.TagRef = Tag.TagId
				<!--- Pass in the PostId --->
				AND PostTagLookup.PostRef = #arguments.postId#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="tagExists" access="private" returnType="boolean" output="false"
			hint="Returns true or false if an entry exists. Used in this cfc and ProxyController.cfc to verify that the category does not exist.">
		<cfargument name="id" type="uuid" required="false">
		<cfargument name="name" type="string" required="false">
		<cfset var checkC = "">

		<!--- must pass either ID or name, but not obth --->
		<cfif (not isDefined("arguments.id") and not isDefined("arguments.name")) or (isDefined("arguments.id") and isDefined("arguments.name"))>
			<cfset variables.utils.throw("tagExists method must be passed id or name, but not both.")>
		</cfif>
			
		<cfquery name="Data" dbtype="hql">
			SELECT 
				TagId
			FROM Tag
			WHERE 0=0
			<cfif isDefined("arguments.id")>
				AND TagUuid = <cfqueryparam value="#arguments.id#" cfsqltype="cf_sql_varchar" maxlength="35">
			</cfif>
			<cfif isDefined("arguments.name")>
				AND Tag = <cfqueryparam value="#arguments.name#" cfsqltype="cf_sql_varchar" maxlength="100">
			</cfif>
				AND BlogRef = #application.BlogDbObj.getBlogId()#
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset TagFound = true>
		<cfelse>
			<cfset TagFound = false>
		</cfif>
		
		<cfreturn TagFound>

	</cffunction>
			
	<cffunction name="postTagExists" access="private" returnType="boolean" output="false"
			hint="Returns true or false if the relationship between a post and a tag exists. Used to determine whether to insert records into the PostTagLookup table in order to prevent duplicate records.">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the tag, tagId or the tagUuid must be sent in --->
		<cfargument name="tag" type="string" default="" required="false">
		<cfargument name="tagId" type="numeric" default="" required="false">
		<cfargument name="tagUuid" type="any" default="" required="false">
			
		<!--- Load the tag object by the tagId  --->
		<cfif len(arguments.tagId) and isNumeric(tagId)>
			<cfset TagRefObj = entityLoadByPK("Tag", arguments.tagId)>
		<cfelseif len(arguments.tag)>
			<!--- Load the tag object by the tag  --->
			<cfset TagRefObj = entityLoad("Tag", { Tag = arguments.tag }, "true" )>
		<cfelseif len(arguments.tagUuid)>
			<!--- Load the tag object with the tag UUID  --->
			<cfset TagRefObj = entityLoad("Tag", { TagUuid = arguments.tagUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>
			<cfquery name="Data" dbtype="hql">
				SELECT new Map(
					PostTagLookupId as PostTagLookupId
				)
				FROM PostTagLookup
				WHERE 0=0
					AND TagRef = #TagRefObj.getTagId()#
					AND PostRef = #arguments.postId#
			</cfquery>

			<cfif arrayLen(Data)>
				<cfset postTagExists = true>
			<cfelse>
				<cfset postTagExists = false>
			</cfif>
		<cfelse>
			<cfset postTagExists = false>
		</cfif>
		
		<cfreturn postTagExists>

	</cffunction>
			
	<cffunction name="assignTag" access="public" returnType="numeric" output="false"
			hint="Assigns postId to a Tag">
		<cfargument name="postId" type="numeric" required="true">
		<!--- Either the Tag, TagId or the TagUuid must be sent in --->
		<cfargument name="tag" type="string" default="" required="false">
		<cfargument name="tagId" type="numeric" default="" required="false">
		<cfargument name="tagUuid" type="any" default="" required="false">
		
		<cfset var Data = "">
			
		<!--- Load the Tag object by the TagId  --->
		<cfif len(arguments.tagId) and isNumeric(tagId)>
			<cfset TagRefObj = entityLoadByPK("Tag", arguments.TagId)>
		<cfelseif len(arguments.tag)>
			<!--- Load the tag object by the tag  --->
			<cfset TagRefObj = entityLoad("Tag", { Tag = arguments.tag }, "true" )>
		<cfelseif len(arguments.tagUuid)>
			<!--- Load the tag object with the tag UUID  --->
			<cfset TagRefObj = entityLoad("Tag", { TagUuid = arguments.tagUuid }, "true" )>
		</cfif>
			
		<!--- Get the Post Id--->
		<cfset PostRefObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		
		<!--- Are both of our objects defined? The entityLoad function will only create an object if the filters match existing records. --->
		<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>
			
			<!--- See if the relationship exists. Note: HQL does not like when the primary keys are in a cfqueryparam tag. Sigh. I think that this is OK here. --->
			<cfquery name="Data" dbtype="hql">
				SELECT new Map(
					PostTagLookupId as PostTagLookupId
				)
				FROM PostTagLookup
				WHERE 0=0
					AND TagRef = #TagRefObj.getTagId()#
					AND PostRef = #arguments.postId#
			</cfquery>

			<cfif arrayLen(Data)>
				<cfreturn Data[1]["PostTagLookupId"]>
			<cfelse><!---<cfif arrayLen(Data)>--->
				<!--- Load the entity. --->
				<cfset PostTagObj = entityNew("PostTagLookup")>
				<!--- Use the entity objects to set the data. --->
				<cfset PostTagObj.setTagRef(TagRefObj)>
				<cfset PostTagObj.setPostRef(PostRefObj)>
				<cfset PostTagObj.setDate(variables.blog.blogNow())>

				<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
				<cfset EntitySave(PostTagObj)>

				<!--- Return the TagId --->
				<cfreturn PostTagObj.getPostTagLookupId()>
			</cfif><!---<cfif arrayLen(Data)>--->
		<cfelse><!---<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>--->
			<!--- Return a zero indicating that something went wrong. The Tag or post does not exist. --->
			<cfreturn 0>
		</cfif><!---<cfif isDefined("TagRefObj") and isDefined("PostRefObj")>--->
			
		<!--- There is nothing to flush, tags don't have a pod as yet. --->
				
	</cffunction>

	<cffunction name="assignTags" access="public" returnType="void" output="false"
			hint="Assigns a postId to multiple categories">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="tagids" type="string" required="true">

		<cfset var i=0>

		<!--- Loop through categories --->
		<cfloop index="i" from="1" to="#listLen(arguments.tagids)#">
			<cfset assignTag(postId=arguments.postId,tagUuid=listGetAt(tagids,i))>
		</cfloop>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>
			
	<cffunction name="addTag" access="public" returnType="uuid" roles="admin,AddTag,ManageTag" output="false"
			hint="Adds a tag.">
		<cfargument name="name" type="string" required="true">
		<cfargument name="alias" type="string" required="false">

		<cfset var checkC = "">
		<cfset var uuid = createUUID()>

		<cfif tagExists(name="#arguments.name#")>
			<cfset variables.utils.throw("#arguments.name# already exists as a tag.")>
		</cfif>
			
		<!--- Create the alias if it was not sent --->
		<cfif not len(arguments.alias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the tag --->
			<cfset arguments.alias = application.blog.makeAlias(arguments.tag)>
		</cfif>
			
		<cftransaction>
			<!--- Load the blog table and get the first record (there only should be one record). This will pass back an object with the value of the blogId. --->
			<cfset BlogDbObj = entityLoadByPK("Blog", application.BlogDbObj.getBlogId())>
			<!--- Load the entity. --->
			<cfset TagDbObj = entityNew("Tag")>
			<!--- Use the entity objects to set the data. --->
			<cfset TagDbObj.setBlogRef(blogRef)>
			<cfset TagDbObj.setTagUuid(uuid)>
			<cfset TagDbObj.setTagAlias(arguments.alias)>
			<cfset TagDbObj.setTag(arguments.name)>
			<cfset TagDbObj.setDate(variables.blog.blogNow())>

			<!--- Save it. Note: updates will automatically occur on persisted objects if the object notices any change. We don't  have to use entity save after the Entity has been loaded and saved. --->
			<cfset EntitySave(TagDbObj)>
		</cftransaction>
				
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

		<cfreturn id>
	</cffunction>

	<cffunction name="saveTag" access="public" returnType="numeric" output="false"
			hint="Saves a tag.">
		<!--- Pass in the tagId if you want to update the record. The tag is always required. --->
		<cfargument name="tagId" type="any" default="" required="false">
		<cfargument name="tagUuid" type="any" default="" required="false" hint="Used when importing data from previous versions of BlogCfc">
		<cfargument name="tag" type="string" required="true">
		<cfargument name="tagAlias" type="string" default="" required="false">
			
		<!--- Create the alias --->
		<cfif not len(arguments.tagAlias)>
			<!--- If the alias was not sent, create a new SES friendly alias using the tag --->
			<cfset newAlias = application.blog.makeAlias(arguments.tag)>
		<cfelse>
			<!--- Check to see if the alias is formatted properly. --->
			<cfif reFind("[^[:alnum:] -]", arguments.tagAlias)>
				<!--- The alias contains something other than letters, numbers, spaces, or hyphens. Create a new alias using the tag and continue. --->
				<!--- Create a new SES friendly alias using the tag --->
				<cfset newAlias = application.blog.makeAlias(arguments.tag)>
			<cfelse>
				<!--- Use the provided alias --->
				<cfset newAlias = arguments.tagAlias>
			</cfif>
		</cfif>
					
		<!--- See if the record exists --->
		<cfset getTag = this.getTag(tag=arguments.tag)>
		<cfif arrayLen(getTag) and isNumeric(getTag[1]["TagId"])>
			<!--- Set the TagId --->
			<cfset arguments.tagId = getTag[1]["TagId"]>
		</cfif>
		
		<!--- Insert or update the record. --->
		<cfif len(arguments.tagId)>
			<cftransaction>
				<!--- Update the record. --->
				<cfquery name="Data" dbtype="hql">
					UPDATE Tag
					SET
					<cfif len(arguments.tagUuid)>
						TagUuid = <cfqueryparam value="#arguments.tagUuid#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
					<cfif len(arguments.tagAlias)>
						TagAlias = <cfqueryparam value="#arguments.tagAlias#" cfsqltype="cf_sql_varchar" maxlength="75">,
					</cfif>
						Tag = <cfqueryparam value="#arguments.tag#" cfsqltype="cf_sql_varchar" maxlength="50">
					WHERE 0=0
						AND TagId = <cfqueryparam value="#arguments.tagId#" cfsqltype="cf_sql_integer">
				</cfquery>
			</cftransaction>
			<cfreturn arguments.tagId>
				
		<cfelse><!---<cfif len(arguments.tagId)>--->
			
			<!--- Insert the record --->
			<cfif len(arguments.tagUuid)>
				<cfset tagUuid = arguments.tagUuid>
			<cfelse>
				<cfset tagUuid = createUUID()>
			</cfif>
			<cftransaction>
				<!--- Create a new tag entity --->
				<cfset TagDbObj = entityNew("Tag")>
				<cfset TagDbObj.setTagUuid(TagUuid)>
				<cfset TagDbObj.setTag(arguments.tag)>
				<cfset TagDbObj.setTagAlias(newAlias)>
				<cfset TagDbObj.setDate(variables.blog.blogNow())> 
				<cfset TagDbObj.setBlogRef(application.BlogDbObj)>
				<!---Save it--->
				<cfset EntitySave(TagDbObj)>
			</cftransaction>
			
			<!--- Return the new Id --->
			<cfreturn TagDbObj.getTagId()>
		
		</cfif><!---<cfif len(arguments.tag)>--->
					
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>
			
	<cffunction name="savePostTags" access="public" returnType="string" output="false"
			hint="Attaches a list of categories to a given post.">
		<!--- Pass in the tagId if you want to update the record. The tag is always required. --->
		<cfargument name="postId" type="any" default="" required="true">
		<cfargument name="tagIdList" type="string" required="true">
			
		<!--- Paramaterize the arguments since these are entities and can't use cfqueryparam. --->
		<cfparam name="local.thisPostId" default="#arguments.postId#" type="integer" maxlength="9">
		<cfparam name="local.thisTagIdList" default="#arguments.tagIdList#" type="string" maxlength="35">
		<cfparam name="local.thisBlogId" default="#application.BlogDbObj.getBlogId()#" type="integer" maxlength="9">
	
		<!---Debugging carriage--->
		<cfset debug = 0>

		<!---******************************************************************************************************** 
			Delete categories that are no longer used
		*********************************************************************************************************--->

		<!--- Note: 'PostTagLookup.TagRef as TagId' alone brings back the entire Tag entity object. --->
		<cfquery name="getTagsNotInList" dbtype="hql">
			SELECT new Map (
				PostTagLookup.TagRef.TagId as TagId
			)
			FROM  
				PostTagLookup as PostTagLookup
				JOIN PostTagLookup.TagRef as Tag
				JOIN PostTagLookup.PostRef as Post
			WHERE 
				PostTagLookup.PostRef = #thisPostId#
				AND PostTagLookup.TagRef NOT IN (#thisTagIdList#)
				AND Post.BlogRef = #thisBlogId#		

		</cfquery>

		<!--- Loop through the recordset and delete these records in the PostTagLookup table. Unfortunately there is no clean way that I know of to get a value list from an Orm query, so we will do this one by one. --->
		<cfif arrayLen(getTagsNotInList)>
			<cfloop from="1" to="#arrayLen(getTagsNotInList)#" index="i">
				<cfset tagId = getTagsNotInList[i]["TagId"]>
				<cfif debug><cfdump var="#tagId#"></cfif>
				<!--- 2026-09-30: sibling of the variables.blog.categories.savePostCategories() bug fixed the same day (see
				[[savepostcategories-global-delete-bug-2026-09-30]]) - this DELETE was missing the same PostRef
				scope the SELECT above it already has, so saving any post that dropped a tag wiped that tag off
				every post site-wide that had ever been tagged with it, not just this one. --->
				<cfquery name="deleteExcessTags" dbtype="hql">
					DELETE
					FROM
						PostTagLookup as PostTagLookup
					WHERE
						PostTagLookup.PostRef = #thisPostId#
						AND PostTagLookup.TagRef = #tagId#
				</cfquery>
			</cfloop>
		</cfif>

		<!---******************************************************************************************************** 
			Determine whether to insert the record
		*********************************************************************************************************--->

		<!--- Loop through the new tag id list --->
		<cfloop list="#tagIdList#" index="i">
			<cfif debug><cfoutput>i: #i#</cfoutput><br/></cfif>

			<!---Reset the getPostTag array prior to making a new query--->
			<cfset getPostTag = []>

			<!--- 
			Determine if this is record is already in the PostTagLookup table. 
			Note: 'PostTagLookup.TagRef as TagId' alone brings back the entire tag entity object. 
			--->
			<cfquery name="getPostTag" dbtype="hql">
				SELECT new Map (
					PostTagLookup.TagRef.TagId as TagId
				)
				FROM  
					PostTagLookup as PostTagLookup
					JOIN PostTagLookup.TagRef as Tag
					JOIN PostTagLookup.PostRef as Post
				WHERE 
					PostTagLookup.PostRef = #thisPostId#
					AND PostTagLookup.TagRef = #i#
					AND Post.BlogRef = #thisBlogId#		
			</cfquery>
			<cfif debug><cfdump var="#getPostTag#"></cfif>

			<!--- If the record is not found, insert it. Otherwise leave the current record intact. --->
			<cfif arrayLen(getPostTag) eq 0>
				<cfif debug>Insert tagId: <cfoutput>#i#</cfoutput></cfif>
				<!--- Load the entities that will be used to populate the PostTagLookup entity --->
				<cfset PostDbObj = entityLoadByPK("Post", postId)>
				<cfset TagDbObj = entityLoadByPK("Tag", i)>

				<!--- Create a new post lookup entity --->
				<cfset PostTagLookupDbObj = entityNew("PostTagLookup")>
				<cfset PostTagLookupDbObj.setPostRef(PostDbObj)>
				<cfset PostTagLookupDbObj.setTagRef(TagDbObj)>
				<cfset PostTagLookupDbObj.setDate(variables.blog.blogNow())>
				<!--- Save it --->
				<<cfset EntitySave(PostTagLookupDbObj)>
			</cfif>

		</cfloop>
					
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->
		
		<cfreturn arguments.tagIdList>

	</cffunction>
					
	<cffunction name="removeTag" access="public" returnType="void" output="false"
			hint="Deletes a relationshp between a post and a tag.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="tagId" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
		<!--- Load the tag object --->
		<cfset TagDbObj = entityLoad("Tag", { TagUuid = arguments.tagId }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostTagLookup
			WHERE PostRef = #PostDbObj#
			AND TagRef = #TagDbObj#
		</cfquery>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>

	<cffunction name="removeTags" access="public" returnType="void" output="false"
			hint="Remove all tags from an entry.">
		<cfargument name="postId" type="numeric" required="true">
			
		<!--- Load the post object --->
		<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			
		<!--- Delete the record in the lookup table. --->
		<cfquery name="Data" dbtype="hql">
			DELETE FROM PostTagLookup
			WHERE PostRef = #PostDbObj#

		</cfquery>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>

	<cffunction name="deleteTag" access="public" returnType="void" roles="admin,ManageTags" output="false"
			hint="Deletes a tag.">
		<cfargument name="id" type="uuid" required="true">
			
		<!--- Load the tag entity by the TagUuid --->
		<cfset TagDbObj = entityLoad("Tag", { TagUuid = arguments.id }, "true" )>
		<!--- Delete this record --->
		<cfset EntityDelete(TagDbObj)>
		<!--- And delete the variable to ensure that the record is deleted from ORM memory. --->
		<cfset void = structDelete( variables, "TagDbObj" )>
			
		<!--- Tags don't have a pod, there is nothing to flush in the cache --->

	</cffunction>
</cfcomponent>
