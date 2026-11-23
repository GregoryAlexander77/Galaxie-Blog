<cfcomponent displayName="Posts" extends="ApiBase" output="false" hint="Posts and pages: saving, the post grids, categories and tags, the hero, cover and scene, page collections, the homepage and menu settings, revisions, autosave, scheduled releases and admin notes. Called by the browser (2026-11-22, split out of ProxyController.cfc).">

				
	<!---******************************************************************************************************
		Kendo Dropdowns
	*******************************************************************************************************--->
					
	<cffunction name="getCategoriesForDropdown" access="remote" returnformat="json" output="false" 
		hint="Returns a json array to populate the categories dropdown.">
		<cfargument name="parentCategory" default="false" required="false">
		<cfargument name="childCategory" default="false" required="false">
		<cfargument name="csrfToken" default="" required="false">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Get the categories, don't use the cached values. --->
		<cfset Data = application.blog.categories.getCategories(false)>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="getTagsForDropdown" access="remote" returnformat="json" output="false" 
		hint="Returns a json array to populate the tags dropdown.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!--- Get the categories, don't use the cached values. --->
		<cfset Data = application.blog.tags.getTags(false)>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
			
	<!--- Related posts dropdown --->
	<cffunction name="getRelatedPostsForDropdown" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the related posts dropdown.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" required="no" default="">
		<!--- Unused argument needed to prevent a bug after CF2023 Update 14 --->
		<cfargument name="_" required="no" default="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14.">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!--- Get the related posts, don't  use the cached values. --->
		<cfset Data = application.blog.posts.getRelatedPosts(postId=arguments.postId)>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="getPostsTitleAndId" access="remote" returnformat="json" output="false" 
			hint="Returns a json array of all of the posts title and id to populate the related posts dropdown.">
		<cfargument name="csrfToken" default="" required="true">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!--- Get the related posts, even ones that are not yet released --->
		<cfset Data = application.blog.posts.getPostsTitleAndId(released=false)>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="includeDataHandle" value="false">
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<!---****************************************************************************************************
		Post Grid functions
	******************************************************************************************************--->

	<cffunction name="getPostsForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the recent comments grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<cfargument name="showPages" required="yes" default="false">
		<cfargument name="showBlogPosts" required="yes" default="true">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="fullName" required="no" default="" hint="Changed from user to fix a Post Grid error">
		<cfargument name="alias" required="no" default="">
		<cfargument name="title" required="no" default="">
		<cfargument name="description" required="no" default="">
		<cfargument name="body" required="no" default="">
		<cfargument name="moreBody" required="no" default="">
		<cfargument name="released" required="no" default="">
		<cfargument name="datePosted" required="no" default="" hint="Changed from posted to fix a Post Grid error">
		<!--- This is not used as a logical argument, however, with strict argument matching after CF 2023 update 14, the grid will send this variable to the cfc and cause an error.  --->
		<cfargument name="blogSortDate" required="no" default="" hint="Added argument to fix a Post Grid error. This argument does nothing but it is needed after June 2025">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AddPost,EditPost,ReleasePost')>	
			
		<cfinvoke component="#application.blog.posts#" method="getPosts" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->			
			<!--- We always want to show removed posts on this grid --->
			<cfinvokeargument name="showRemovedPosts" value="true"/>
			<cfif arguments.fullName neq ''>
				<cfinvokeargument name="user" value="#arguments.fullName#"/>
			</cfif>
			<cfif arguments.alias neq ''>
				<cfinvokeargument name="alias" value="#arguments.alias#"/>
			</cfif>
			<cfif arguments.title neq ''>
				<cfinvokeargument name="title" value="#arguments.title#"/>
			</cfif>
			<cfif arguments.description neq ''>
				<cfinvokeargument name="description" value="#arguments.description#"/>
			</cfif>
			<cfif arguments.body neq ''>
				<cfinvokeargument name="body" value="#arguments.body#"/>
			</cfif>
			<cfif arguments.moreBody neq ''>
				<cfinvokeargument name="moreBody" value="#arguments.moreBody#"/>
			</cfif>
			<cfif arguments.datePosted neq ''>
				<cfinvokeargument name="posted" value="#arguments.datePosted#"/>
			</cfif>
			<cfinvokeargument name="showPages" value="#arguments.showPages#"/>
			<cfinvokeargument name="showBlogPosts" value="#arguments.showBlogPosts#"/>
			<cfinvokeargument name="released" value="#arguments.released#"/>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
			
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="updatePostViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the released column from the post grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="no" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
		<cfargument name="emailSubscriber" required="no" default="true" hint="Determines whether to email the subscribers">
			
		<cfset response[ "promptToEmailSubscriber" ] = false />
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>
		<!--- Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid. ---> 

		<cftransaction>
			<!--- Loop thru the struct. --->
			<cfloop array="#thisStruct#" index="i">
				<!--- We are only looking for the CommentId. If we were editing other fields, use the column name and extract them. Note: some of the variables may not come thru if they are empty. Use error catching here to catch and continue processing if there is an error.  --->
				<cfparam name="postId" default="" type="any">
				<cfparam name="released" default="" type="any">
				<cftry>
					<!--- Get the selected values of the fields --->
					<cfset postId = i['postId']>
					<cfset released = i['released']>
					<cfcatch type="any">
						<cfset error = "one of the variables was not defined.">
					</cfcatch>
				</cftry>

				<!--- Update the database. --->
				<!--- Load the post entity. --->
				<cfset PostDbObj = entityLoad("Post", { PostId = postId }, "true" )>
				<!--- Set the approved column --->
				<cfset PostDbObj.setReleased( "#released#" )>
				<!--- Save it --->
				<cfset EntitySave(PostDbObj)>

			</cfloop>
					
			<!--- Send email if the post was just released. --->
			<cfif arguments.released and arguments.emailSubscriber>
				<!--- Determine if this is eligible for emailing. --->
				<cfset promptToEmailToSubscribers = application.blog.posts.promptToEmailToSubscribers(postId=arguments.postId)>
				<cfif promptToEmailToSubscribers and application.blog.getReleasedPostEmailMode() eq "auto">
					<!--- Blog Options, Subscriber Email is set to send automatically (2026-10-12): email it now instead of asking. --->
					<cfset application.blog.posts.sendPostEmailToSubscribers(postId=arguments.postId)>
					<cfset response[ "emailSent" ] = true />
				<cfelseif promptToEmailToSubscribers>
					<!--- Send a response indicating that the client should raise a yes/no dialog and ask if the subscribers should be emeiled. --->
					<cfset response[ "promptToEmailSubscriber" ] = true />
				</cfif>
			</cfif><!---<cfif arguments.released and arguments.emailSubscriber>--->

		</cftransaction>
					
		<!--- Send back the postId --->	
		<cfset response[ "postId" ] = arguments.postId />
					
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
		<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
		
	</cffunction>
			
	<cffunction name="updatePostViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the post via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="postId" type="numeric" required="yes" hint="Pass in the postId">
		<cfargument name="released" type="boolean" required="yes" hint="Is this post released?">
		<cfargument name="emailSubscriber" required="no" default="true" hint="Determines whether to email the subscribers">
			
		<cfset response[ "promptToEmailSubscriber" ] = false />
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>

		<cftransaction>

			<!--- Update the database. --->
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<!--- Set the released column --->
			<cfset PostDbObj.setReleased( "#arguments.released#" )>
			<!--- Save it --->
			<cfset EntitySave(PostDbObj)>

		</cftransaction>
				
		<!--- Send email if the post was just released. --->
		<cfif arguments.released and emailSubscriber>
			<!--- Determine if this is eligible for emailing. --->
			<cfset promptToEmailToSubscribers = application.blog.posts.promptToEmailToSubscribers(postId=arguments.postId)>
			<cfif promptToEmailToSubscribers and application.blog.getReleasedPostEmailMode() eq "auto">
				<!--- Blog Options, Subscriber Email is set to send automatically (2026-10-12): email it now instead of asking. --->
				<cfset application.blog.posts.sendPostEmailToSubscribers(postId=arguments.postId)>
				<cfset response[ "emailSent" ] = true />
			<cfelseif promptToEmailToSubscribers>
				<!--- Send a response indicating that the client should raise a yes/no dialog and ask if the subscribers should be emeiled. --->
				<cfset response[ "promptToEmailSubscriber" ] = true />
			</cfif>
		</cfif>

		<!--- Send back the postId --->	
		<cfset response[ "postId" ] = arguments.postId />
		
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
		<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
		
	</cffunction>
				
	<cffunction name="removePostViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Removes a post using the kendo grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<cftransaction>
			<!--- Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid. ---> 
			<!--- Loop thru the struct. --->
			<cfloop array="#thisStruct#" index="i">
				<!--- Extract the needed fields. Note: some of the variables may not come thru if they are empty. Use error catching here to catch and continue processing if there is an error.  --->
				<cfparam name="postId" default="" type="any">
				<cftry>
					<!--- Get the selected values of the fields --->
					<cfset postId = i['postId']>
					<cfset released = i['removed']>
					<cfcatch type="any">
						<cfset error = "one of the variables was not defined.">
					</cfcatch>
				</cftry>

				<!--- Update the database. --->
				<!--- Load the entity. --->
				<!--- postId is the loop's value from the grid row. arguments.postId does not exist in this function, so using it made the lookup fail and nothing was removed. --->
				<cfset PostDbObj = entityLoad("Post", { PostId = postId }, "true" )>
				<!--- Set the remove column to true --->
				<cfset PostDbObj.setRemove(1)>
				<!--- Save it --->
				<cfset EntitySave(PostDbObj)>
				<!--- Clear the blog's cached post listings and pages, the same way the post editor's own save and delete do. The cfcache flush below does not clear them. --->
				<cfset application.blog.flushGalaxieCache(type='post', postId='#postId#', relatedPostIdList='#application.blog.posts.getRelatedPostIdList(postId)#')>

			</cfloop>

		</cftransaction>
					
		<!--- flush the cache --->
		<cfcache action="flush"></cfcache>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
    	
		<cfreturn jsonString>
	</cffunction>
				
	<cffunction name="removePostViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Removes a post via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="postId" hint="Pass in the postId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('ReleasePost')>
			
		<cftransaction>

			<!--- Update the database. --->
			<!--- Load the entity. --->
			<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<!--- Set the remove column to true --->
			<cfset PostDbObj.setRemove(1)>
			<!--- Save it --->
			<cfset EntitySave(PostDbObj)>

		</cftransaction>

		<!--- flush the cache --->
		<cfcache action="flush"></cfcache>
					
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = arguments.postId />
		<cfelse>
			<cfset thisResponse = serializeJSON( arguments.postId ) />
		</cfif>
    	
		<cfreturn thisResponse>
	</cffunction>
				
	<!---****************************************************************************************************
		Post functions
	******************************************************************************************************--->
				
	<cffunction name="insertNewPost" access="remote" returnformat="json" output="false" 
			hint="Saves data from the admin user interfaces.">
		<cfargument name="csrfToken" type="string" default="" required="yes">
		<cfargument name="postType" type="string" default="blogPost" required="true">
		<cfargument name="postAlias" type="string" default="" required="false">
		<cfargument name="datePosted" type="string" required="true">
		<cfargument name="timePosted" type="string" required="true">
		<cfargument name="author" type="string" default="" required="true" hint="This will be the userId of the author">
		<cfargument name="title" type="string" default="" required="true">
		<cfargument name="description" type="string" default="" required="true">
		
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!--- Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(postType)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Post type is required</li>">
			</cfif>
			<cfif not len(datePosted)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Date posted is required</li>">
			</cfif>
			<cfif not len(timePosted)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Time posted is required</li>">
			</cfif>
			<cfif not len(author)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Author is required</li>">
			</cfif>
			<cfif not len(title)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Title is required</li>">
			</cfif>
			<cfif not len(description)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Description is required</li>">
			</cfif>
			<!--- See if the title exists --->
			<cfset postTitle = application.blog.posts.getPostTitle(arguments.title)>
				
			<cfif len(postTitle)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Title already exists</li>">
			</cfif>
			
			<cfif not error>
					
				<!--- Save the data --->
				<cfinvoke component="#application.blog.posts#" method="insertNewPost" returnvariable="postId">
					<cfinvokeargument name="postType" value="#arguments.postType#">
					<cfinvokeargument name="datePosted" value="#arguments.datePosted#">
					<cfinvokeargument name="timePosted" value="#arguments.timePosted#">
					<cfinvokeargument name="author" value="#arguments.author#">
					<cfinvokeargument name="title" value="#arguments.title#">
					<cfinvokeargument name="description" value="#arguments.description#">
				</cfinvoke>
				
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- And send the new or updated postId --->
				<cfset response[ "postId" ] = postId />
			<cfelse>
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
				
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
			
	</cffunction>
	
	<cffunction name="savePost" access="remote" returnformat="json" output="false" 
			hint="Saves data from the admin user interfaces.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- If the postId is passed, the function will update the post table. Otherwise it is an insertion. --->
		<cfargument name="postId" type="string" default="" required="false">
		<cfargument name="postType" type="string" default="blogPost" required="false">
		<cfargument name="postAlias" type="string" default="" required="false">
		<cfargument name="datePosted" type="string" required="false">
		<cfargument name="timePosted" type="string" required="false">
		<cfargument name="blogSortDate" type="string" required="false">
		<cfargument name="blogSortDateChanged" type="string" required="false">
		<cfargument name="author" type="string" default="" required="false" hint="This will be the userId of the author">
		<cfargument name="title" type="string" default="" required="false">
		<cfargument name="changeTitleAndLink" type="string" default="false" required="false">
		<cfargument name="description" type="string" default="" required="true">
		<cfargument name="themeId" type="string" default="0" required="false">
		<cfargument name="jsonLd" type="string" default="" required="false" hint="A Json Ld string">
		<cfargument name="post" type="string" default="" required="true" hint="The contents of the post">
		<!--- Media (images, video or maps). There is either zero of one of these send in for an enclosure --->
		<cfargument name="imageMediaId" type="string" default="" required="false" hint="Send the mediaId of the image">
		<cfargument name="videoMediaId" type="string" default="" required="false" hint="The video's mediaId">
		<cfargument name="mapId" type="string" default="" required="false" hint="The mapId">
		<cfargument name="postCategories" type="string" default="" required="false" hint="This can have 0 or more items">
		<cfargument name="postTags" type="string" default="" required="false" hint="This can have 0 or more items">
		<cfargument name="pageCollectionIdList" type="string" default="" required="false" hint="Which Page Collection(s) this Page belongs to - only meaningful when the post is a Page.">
		<cfargument name="relatedPosts" type="string" default="" required="false" hint="This can have 0 or more items">
		<cfargument name="released" type="boolean" default="true" required="no">
		<cfargument name="allowComment" type="boolean" default="true" required="no">
		<cfargument name="promote" type="boolean" default="false" required="no">
		<cfargument name="displayOnRss" type="boolean" default="true" required="no">
		<cfargument name="readAccess" type="string" default="(unchanged)" required="no" hint="Who can read it (2026-11-19, members-only step 1): empty = everyone, members = signed-in members. Anything else is saved as members, so a mistake never opens a post; left out, the post keeps what it has.">
		<cfargument name="remove" type="boolean" default="false" required="no">
		<cfargument name="redirectUrl" type="string" required="false" default="">
		<cfargument name="redirectType" type="string" required="false" default="">
		<cfargument name="emailSubscriber" required="no" default="true" hint="Determines whether to email the subscribers">
		<cfargument name="restoredFrom" default="" required="false" hint="Set when the text came from the Revision history window's Restore (2026-11-18): the revision is kept as Restored.">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		<!--- The postContent may not be defined when using a cfinclude --->
		<cfparam name="postContent" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(datePosted)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Date posted is required</li>">
			</cfif>
			<cfif not len(timePosted)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Time posted is required</li>">
			</cfif>
			<cfif not len(author)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Author is required</li>">
			</cfif>
			<cfif not len(title)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Title is required</li>">
			</cfif>
			<cfif not len(description)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Description is required</li>">
			</cfif>
			<!--- Get the post header to determine if we should display an error if there is not a post. A post may not be available when there is a cfinclude in the post header ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) . --->
			<cfset getPost = application.blog.posts.getPostByPostId(arguments.postId,true,true)>
			<cfset postHeader = getPost[1]["PostHeader"]>
			<!--- Raise an error if the post content is not sent and there is no cfinclude in the post header column --->
			<cfif not len(arguments.post) and not len(postHeader)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Post is required</li>">
			</cfif>
					
			<!--- *************************** Format the post content. *************************** --->
			<!--- Remove special tags that we changed to bypass Global Script Protection- this removes any <attachScript tags and replaces them with <script as well as handling css and meta tags the same way.  --->
			<cfset arguments.post = StringUtilsObj.sanitizeStrForDb(arguments.post)>
					
			<!--- Render the more tag if it has &lt; and &gt; or comments surrounding it. --->
			<cfset arguments.post = RendererObj.renderMoreTagFromTinyMce(arguments.post)>
					
			<!--- When we are viewing a gallery in the tinymce editor, we are looking at a prepared gallery that has iFrames in order for tinymce to show the galleries correctly. However, we want to strip the iframes out and generate new gallery code from the database. The following function will take care of this and return the proper HTML code prior to inserting the post into the database. Note: the post may not be sent in when using a cfinclude or other directive. --->
			<!--- A post can be empty when its header shows a scene (the scene is the whole post, 2026-11-08). --->
			<cfset postContent = "">
			<cfif len(arguments.post)>
				<cfinvoke component="#application.jsoupComponentPath#" method="removeGalleryIframes" returnvariable="postContent">
					<cfinvokeargument name="post" value="#arguments.post#">
				</cfinvoke>
			</cfif>
			<!---<cfoutput>removeGalleryIframes: #postContent#</cfoutput>--->
			
			<cfif not error>
					
				<!--- Save the data --->
				<!--- Revision history (2026-11-18): a post with no revisions yet is kept as it was before this save, as Original. --->
				<cfset application.blog.getPostRevisions().keepOriginal(val(arguments.postId))>
				<cfinvoke component="#application.blog.posts#" method="savePost" returnvariable="postId">
					<cfif len(arguments.postId)>
						<cfinvokeargument name="postId" value="#arguments.postId#">
					</cfif>
					<cfinvokeargument name="postType" value="#arguments.postType#">
					<cfinvokeargument name="datePosted" value="#arguments.datePosted#">
					<cfinvokeargument name="timePosted" value="#arguments.timePosted#">
					<cfinvokeargument name="blogSortDate" value="#arguments.blogSortDate#">
					<cfinvokeargument name="blogSortDateChanged" value="#arguments.blogSortDateChanged#">
					<cfinvokeargument name="author" value="#arguments.author#">
					<cfinvokeargument name="title" value="#arguments.title#">
					<cfinvokeargument name="changeTitleAndLink" value="#arguments.changeTitleAndLink#">	
					<!--- The post alias is dependent upon the title. --->
					<cfinvokeargument name="postAlias" value="#postAlias#">
					<cfinvokeargument name="description" value="#arguments.description#">
					<cfinvokeargument name="themeId" value="#arguments.themeId#">
					<cfinvokeargument name="jsonLd" value="#arguments.jsonLd#">
					<cfinvokeargument name="post" value="#postContent#">
					<cfinvokeargument name="imageMediaId" value="#arguments.imageMediaId#">
					<cfinvokeargument name="videoMediaId" value="#arguments.videoMediaId#">
					<cfinvokeargument name="mapId" value="#arguments.mapId#">
					<cfinvokeargument name="postCategories" value="#arguments.postCategories#">
					<cfinvokeargument name="postTags" value="#arguments.postTags#">
					<cfinvokeargument name="pageCollectionIdList" value="#arguments.pageCollectionIdList#">
					<cfinvokeargument name="relatedPosts" value="#arguments.relatedPosts#">
					<cfinvokeargument name="released" value="#arguments.released#">
					<cfinvokeargument name="allowComment" value="#arguments.allowComment#">
					<cfinvokeargument name="promote" value="#arguments.promote#">
					<cfinvokeargument name="displayOnRss" value="#arguments.displayOnRss#">
					<cfinvokeargument name="readAccess" value="#arguments.readAccess eq '(unchanged)' ? '(unchanged)' : (structKeyExists(application, 'members') ? application.members.normalizeReadAccess(arguments.readAccess) : (len(trim(arguments.readAccess)) ? 'members' : ''))#">
					<cfinvokeargument name="remove" value="#arguments.remove#">
					<cfinvokeargument name="redirectUrl" value="#arguments.redirectUrl#">
					<cfinvokeargument name="redirectType" value="#arguments.redirectType#">
					<cfinvokeargument name="emailSubscriber" value="#arguments.emailSubscriber#">
				</cfinvoke>

				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- And send the new or updated postId --->
				<cfset response[ "postId" ] = postId />
				<!--- Saved, so this person's autosave of it is no longer needed (2026-11-18, PostAutosave.cfc). --->
				<cftry>
					<cfset application.blog.getPostAutosave().discard(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)))>
					<cfcatch type="any"></cfcatch>
				</cftry>
				<!--- Revision history (2026-11-18, PostRevisions.cfc): the post as it is after this save. --->
				<cfset application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)), len(arguments.restoredFrom) ? "Restored" : "")>
				<!--- Whether it's on the homepage now (2026-10-21): the editor says so when a post or page is first released. --->
				<cftry>
					<cfset response[ "frontPage" ] = application.blog.pageCollections.getFrontPageStatus(val(postId)) />
					<cfcatch type="any"><cfset response[ "frontPage" ] = {} /></cfcatch>
				</cftry>
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
				
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
	
	</cffunction>
				
	<cffunction name="savePostHeader" access="remote" returnformat="json" output="false" 
			hint="Saves data to the Post.PostHeader column. Used for cfincludes and directives.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- If the postId is passed, the function will update the post table. Otherwise it is an insertion. --->
		<cfargument name="postId" type="string" default="" required="false">
		<cfargument name="postHeader" type="string" default="" required="false">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>
			
			<cfif not error>
					
				<!--- Save the data --->
				<cfset application.blog.getPostRevisions().keepOriginal(val(arguments.postId))>
				<cfinvoke component="#application.blog.posts#" method="savePostHeader" returnvariable="postId">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="postHeader" value="#postHeader#">
				</cfinvoke>
				
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- Revision history (2026-11-18). --->
				<cfset application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)))>
				<!--- And send the new or updated postId --->
				<cfset response[ "postId" ] = postId />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
	</cffunction>
				
	<cffunction name="savePostCss" access="remote" returnformat="json" output="false" 
			hint="Saves data to the Post.Css column.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- If the postId is passed, the function will update the post table. Otherwise it is an insertion. --->
		<cfargument name="postId" type="string" default="" required="false">
		<cfargument name="postCss" type="string" default="" required="false">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>
			
			<cfif not error>
					
				<!--- Save the data --->
				<cfset application.blog.getPostRevisions().keepOriginal(val(arguments.postId))>
				<cfinvoke component="#application.blog.posts#" method="savePostCss" returnvariable="postId">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="postCss" value="#application.Udf.unpackFromBrowser(arguments.postCss)#">
				</cfinvoke>
				
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- Revision history (2026-11-18). --->
				<cfset application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)))>
				<!--- And send the new or updated postId --->
				<cfset response[ "postId" ] = postId />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
	</cffunction>
				
	<cffunction name="savePostReadAccess" access="remote" returnformat="json" output="false"
			hint="Saves who can read a post from the Visibility window in Edit Post (2026-11-20). Normalized the same way savePost does it, so a mistake never opens a post.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" type="string" default="" required="true">
		<cfargument name="readAccess" type="string" default="" required="false">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var savedAccess = "">

		<cfif not verifyCsrfToken(arguments.csrfToken)>
			<cfreturn application.serverProduct eq 'Lucee' ? "Invalid token" : serializeJSON("Invalid token")>
		</cfif>

		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cfset savedAccess = structKeyExists(application, 'members') ? application.members.normalizeReadAccess(arguments.readAccess) : (len(trim(arguments.readAccess)) ? 'members' : '')>
			<cfset application.blog.posts.savePostReadAccess(val(arguments.postId), savedAccess)>
			<cfset response["success"] = true>
			<cfset response["readAccess"] = savedAccess>
		<cfelse>
			<cfset response["errorMessage"] = "<ul><li>Not logged on</li></ul>">
		</cfif>

		<cfreturn application.serverProduct eq 'Lucee' ? response : serializeJSON(response)>
	</cffunction>

	<cffunction name="savePostJavaScript" access="remote" returnformat="json" output="false" 
			hint="Saves data to the Post.JavaScript column.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- If the postId is passed, the function will update the post table. Otherwise it is an insertion. --->
		<cfargument name="postId" type="string" default="" required="false">
		<cfargument name="postJavaScript" type="string" default="" required="false">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>
			
			<cfif not error>
					
				<!--- Save the data --->
				<cfset application.blog.getPostRevisions().keepOriginal(val(arguments.postId))>
				<cfinvoke component="#application.blog.posts#" method="savePostJavaScript" returnvariable="postId">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="postJavaScript" value="#postJavaScript#">
				</cfinvoke>
				
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- Revision history (2026-11-18). --->
				<cfset application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)))>
				<!--- And send the new or updated postId --->
				<cfset response[ "postId" ] = postId />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
	</cffunction>
				
	<cffunction name="savePostAlias" access="remote" returnformat="json" output="false" 
			hint="Saves data from the admin user interfaces.">
		<cfargument name="csrfToken" default="" required="true">
		<!--- If the postId is passed, the function will update the post table. Otherwise it is an insertion. --->
		<cfargument name="postId" type="string" default="" required="true">
		<cfargument name="postAlias" type="string" default="" required="true">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(arguments.postAlias)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Alias is required</li>">
			</cfif>
					
			<cfset currentPostAlias = application.blog.posts.getPostAlias(arguments.postAlias)>
				
			<cfif len(currentPostAlias)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Alias already exists</li>">
			</cfif>
			
			<cfif not error>
					
				<!--- Save the data --->
				<cfinvoke component="#application.blog.posts#" method="savePostAlias" returnvariable="postId">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="postAlias" value="#arguments.postAlias#">
				</cfinvoke>
				
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- Send the post alias that was sent for debugging purposes --->
				<cfset response[ "postAlias" ] = arguments.postAlias />
				<!--- And send the new or updated postId --->
				<cfset response[ "postId" ] = arguments.postId />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
	</cffunction>
				
	<cffunction name="deletePost" access="remote" returnformat="json" output="false" 
			hint="Permenantly removes a post from the system">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" type="string" default="" required="false">
		
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>
					
			<!--- Delete it --->
			<cfinvoke component="#application.blog.posts#" method="deletePost" returnvariable="postId">
				<cfinvokeargument name="postId" value="#arguments.postId#">
			</cfinvoke>

			<!--- Set the success response --->
			<cfset response[ "success" ] = true />
			<!--- And send a boolean value --->
			<cfset response[ "sucess" ] = 1 />
						
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn thisResponse>
	</cffunction>
				
	<!---****************************************************************************************************
		Category Grid Functions
	******************************************************************************************************--->
				
	<cffunction name="getCategoriesForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the categories grid."> 
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="categoryAlias" required="no" default="">
		<cfargument name="category" required="no" default="">
		<cfargument name="date" required="no" default="">
		<!--- This is not used as a logical argument, however, with strict argument matching after CF 2023 update 14, the grid will send the extra variables to the cfc and cause an error.  --->
		<cfargument name="postCount" required="no" default="">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditCategory,AddPost,EditPost,ReleasePost')>	
			
		<cfinvoke component="#application.blog.categories#" method="getCategoriesForGrid" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->			
			<cfif arguments.category neq ''>
				<cfinvokeargument name="category" value="#arguments.category#"/>
			</cfif>
			<cfif arguments.categoryAlias neq ''>
				<cfinvokeargument name="alias" value="#arguments.categoryAlias#"/>
			</cfif>
			<cfif arguments.date neq ''>
				<cfinvokeargument name="date" value="#arguments.date#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="updateCategoryViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the category via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="categoryId" type="numeric" required="yes">
		<cfargument name="parentCategoryId" type="numeric" default="0" required="no">
		<cfargument name="category" type="string" required="yes">
		<cfargument name="categoryAlias" type="string" required="yes">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Invalid token</li>">
		</cfif>
			
		<!--- See if the category and category alias already exist before proceeding. --->
		<cfinvoke component="#application.blog.categories#" method="getCategory" returnvariable="getCategory">
			<cfinvokeargument name="parentCategoryId" value="#arguments.parentCategoryId#">
			<cfinvokeargument name="category" value="#arguments.category#">
		</cfinvoke>
		<cfinvoke component="#application.blog.categories#" method="getCategory" returnvariable="getCategoryAlias">
			<cfinvokeargument name="parentCategoryId" value="#arguments.parentCategoryId#">
			<cfinvokeargument name="categoryAlias" value="#arguments.categoryAlias#">
		</cfinvoke>
			
		<!--- Validate the data --->
		<cfif arrayLen(getCategory) and getCategory[1]["CategoryId"] neq arguments.categoryId>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Category already exists</li>">
		</cfif>
		<cfif arrayLen(getCategoryAlias) and getCategoryAlias[1]["CategoryAlias"] neq arguments.categoryAlias>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Category Alias already exists</li>">
		</cfif>
			
		<cfif not error>
			
			<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
			<cfset secureFunction('editCategory')>

			<cftransaction>

				<!--- Update the database. --->
				<!--- Load the category entity. --->
				<cfset CategoryDbObj = entityLoad("Category", { CategoryId = arguments.categoryId }, "true" )>
				<!--- Set the category and alias --->
				<cfset CategoryDbObj.setCategory( arguments.category )>
				<cfset CategoryDbObj.setCategoryAlias( arguments.categoryAlias )>
				<!--- Save it --->
				<cfset EntitySave(CategoryDbObj)>

			</cftransaction>

			<!---For the jsGrid, we need to return: updatedItem: 1 (ie the categoryid)--->
			<cfset response[ "success" ] = true />
			<cfset response[ "categoryId" ] = arguments.categoryId />
		
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "success" ] = false />
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
			
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
		
	</cffunction>
				
	<cffunction name="deleteCategoryViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the comments grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost,ReleasePost')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<!--- 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a category from the Kendo grid never worked. Each row now goes through deleteCategoryViaJsGrid,
		which the jsGrid has always used. --->
		<cfloop array="#thisStruct#" index="i">
			<cfif structKeyExists(i, "CategoryId") and isNumeric(i["CategoryId"])>
				<cfset deleteCategoryViaJsGrid(csrfToken=arguments.csrfToken, categoryId=i["CategoryId"])>
			</cfif>
		</cfloop>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
    	
		<cfreturn jsonString>
	</cffunction>
				
	<cffunction name="deleteCategoryViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Deletes a comment via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="categoryId" hint="Pass in the categoryId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditCategory')>
			
		<cftransaction>
			<!--- Delete the association to the blog table. --->
			<!--- Load the comment entity. --->
			<cfset CategoryDbObj = entityLoad("Category", { CategoryId = arguments.categoryId }, "true" )>
			<!--- Remove the blog reference in order to delete this record --->
			<cfset CategoryDbObj.setBlogRef(javaCast("null",""))>
			<!--- Save it --->
			<cfset EntitySave(CategoryDbObj)>
		</cftransaction>

		<cftransaction>
			<!--- Now, in a different transaction, delete the record. --->
			<!--- Load the comment entity. --->
			<cfset CategoryDbObj = entityLoad("Category", { CategoryId = arguments.categoryId }, "true" )>
			<!--- 2026-10-24: take it off any posts first; the PostCategoryLookup rows point at it, so the delete failed for one that was in use. --->
			<cfset ormExecuteQuery("DELETE FROM PostCategoryLookup WHERE CategoryRef = :ref", { ref = CategoryDbObj })>
			<!--- Delete it --->
			<cfset EntityDelete(CategoryDbObj)>
		</cftransaction>
					
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = arguments.categoryId />
		<cfelse>
			<cfset thisResponse = serializeJSON( arguments.categoryId ) />
		</cfif>
			
		<cfreturn thisResponse>
    	
	</cffunction>
							
	<!---****************************************************************************************************
		Category functions
	******************************************************************************************************--->
				
	<cffunction name="saveCategory" access="remote" returnformat="json" output="false" 
			hint="Saves data from the comment user interfaces.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<!--- If the categoryId is passed, the function will update the category table. Otherwise it is an insertion. --->
		<cfargument name="categoryId" type="string" default="" required="false">
		<cfargument name="parentCategoryId" type="string" default="0" required="false">
		<cfargument name="category" type="string" required="true">
		<cfargument name="CategoryAlias" type="string" default="" required="false">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,EditPage,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(category)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Category is required</li>">
			</cfif>
			<!--- See if the category exists. There is an sipmlified categoryExists function in blog.cfc, however, we want to use this one as we are querying by the parent category. This will return a HQL array --->
			<cfinvoke component="#application.blog.categories#" method="getCategory" returnvariable="categoryExists">
				<cfinvokeargument name="parentCategoryId" value="#arguments.parentCategoryId#">
				<cfinvokeargument name="category" value="#arguments.category#">
			</cfinvoke>
			<!--- Raise an error if the category exists --->
			<cfif arrayLen(categoryExists)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Category already exists</li>">
			</cfif>
			<!--- And finally check the category alias --->
			<cfif len(arguments.categoryAlias)>
				<cfinvoke component="#application.blog.categories#" method="getCategory" returnvariable="categoryAliasExists">
					<cfinvokeargument name="parentCategoryId" value="#arguments.parentCategoryId#">
					<cfinvokeargument name="categoryAlias" value="#arguments.categoryAlias#">
				</cfinvoke>
				<!--- Raise an error if the category exists --->
				<cfif arrayLen(categoryAliasExists)>
					<cfset error = true>
					<cfset errorMessage = errorMessage & "<li>Category Allias already exists</li>">
				</cfif>
			</cfif>
			
			<cfif not error>
				<!--- Insert or update the comment and return the categoryId. --->
				<cfinvoke component="#application.blog.categories#" method="saveCategory" returnvariable="categoryId">
					<cfinvokeargument name="parentCategoryId" value="#arguments.parentCategoryId#">
					<cfinvokeargument name="category" value="#arguments.category#">
					<cfinvokeargument name="categoryAlias" value="#arguments.categoryAlias#">
				</cfinvoke>
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- And send the new or updated categoryId --->
				<cfset response[ "categoryId" ] = categoryId />
				<cfset response[ "parentCategoryRef" ] = arguments.parentCategoryId />
				<cfset response[ "category" ] = arguments.category />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
	</cffunction>
				
	<!---****************************************************************************************************
		Tag Grid Functions
	******************************************************************************************************--->
				
	<cffunction name="getTagsForGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the categories grid.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="gridType" required="yes" default="kendo" hint="Either Kendo or jsGrid">
		<!--- Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL. --->
		<cfargument name="tagAlias" required="no" default="" hint="Changed this from alias to solve errors after a CF update in June 2025">
		<cfargument name="tag" required="no" default="">
		<cfargument name="date" required="no" default="">
		<!--- This is not used as a logical argument, however, with strict argument matching after CF 2023 update 14, the grid will send the postcount variable to the cfc and cause an error.  --->
		<cfargument name="postCount" required="no" default="" hint="New unused argument needed after June 2025">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditCategory,AddPost,EditPost,ReleasePost')>	
			
		<cfinvoke component="#application.blog.tags#" method="getTagsForGrid" returnvariable="Data">
			<!--- Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used. --->			
			<cfif arguments.tag neq ''>
				<cfinvokeargument name="tag" value="#arguments.tag#"/>
			</cfif>
			<cfif arguments.TagAlias neq ''>
				<cfinvokeargument name="alias" value="#arguments.TagAlias#"/>
			</cfif>
		</cfinvoke>
		
		<!--- Return the data as a json object. --->
		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<!--- When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query. --->
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<!--- The Kendo grid is not using the data handle, the jsGrid does. --->
			<cfif gridType eq 'jsGrid'>
				<!--- The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page. ---> 
				<cfinvokeargument name="includeDataHandle" value="true">
				<!--- If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'. --->
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">	
			</cfif>
		</cfinvoke>
		
		<!--- Return the json string. --->
		<cfreturn jsonString>
    
	</cffunction>
				
	<cffunction name="updateTagViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Updates the tag via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="tagId" type="numeric" required="yes">
		<cfargument name="tag" type="string" required="yes">
		<cfargument name="tagAlias" type="string" required="yes">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Invalid token</li>">
		</cfif>
			
		<!--- See if the tag and tag alias already exist before proceeding. --->
		<cfinvoke component="#application.blog.tags#" method="getTag" returnvariable="getTag">
			<cfinvokeargument name="tag" value="#arguments.tag#">
		</cfinvoke>
		<cfinvoke component="#application.blog.tags#" method="getTag" returnvariable="getTagAlias">
			<cfinvokeargument name="tagAlias" value="#arguments.tagAlias#">
		</cfinvoke>
			
		<!--- Validate the data --->
		<cfif arrayLen(getTag) and getTag[1]["TagId"] neq arguments.tagId>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Tag already exists</li>">
		</cfif>
		<cfif arrayLen(getTagAlias) and getTagAlias[1]["TagAlias"] neq arguments.tagAlias>
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Tag Alias already exists</li>">
		</cfif>
			
		<cfif not error>
			
			<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
			<cfset secureFunction('editCategory')>

			<cftransaction>

				<!--- Update the database. --->
				<!--- Load the tag entity. --->
				<cfset TagDbObj = entityLoad("Tag", { TagId = arguments.tagId }, "true" )>
				<!--- Set the tag and alias --->
				<cfset TagDbObj.setTag( arguments.tag )>
				<cfset TagDbObj.setTagAlias( arguments.tagAlias )>
				<!--- Save it --->
				<cfset EntitySave(TagDbObj)>

			</cftransaction>

			<!---For the jsGrid, we need to return: updatedItem: 1 (ie the tagId)--->
			<cfset response[ "success" ] = true />
			<cfset response[ "tagId" ] = arguments.tagId />
		
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "success" ] = false />
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
			
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
		
	</cffunction>
				
	<cffunction name="deleteTagViaKendoGrid" access="remote" returnformat="json" output="false" 
			hint="Returns a json array to populate the tags grid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<!--- Note: when using the Kendo grid, the incoming string arguments will be like so:
		models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"gregoryalexander77@gmail.com","Moderated":false,"PostAlias":"test"}]  --->
		<cfargument name="models" type="string" required="yes" default="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditComment,EditPost,ReleasePost')>

		<!--- Remove the models in the string ---> 
		<cfset thisStr = replaceNoCase(models, 'models=', '', 'one')>
		<!--- Decode the string and make it into an array --->
		<cfset thisStr = urlDecode(thisStr)>
		<!--- Use the deserialize function to get at the underlying data. --->
		<cfset thisStruct = deserializeJson(thisStr, false)>

		<!--- 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a tag from the Kendo grid never worked. Each row now goes through deleteTagViaJsGrid,
		which the jsGrid has always used. --->
		<cfloop array="#thisStruct#" index="i">
			<cfif structKeyExists(i, "TagId") and isNumeric(i["TagId"])>
				<cfset deleteTagViaJsGrid(csrfToken=arguments.csrfToken, tagId=i["TagId"])>
			</cfif>
		</cfloop>
								
    	<cfset jsonString = []><!--- '{"data":null}', --->
    	
		<cfreturn jsonString>
	</cffunction>
				
	<cffunction name="deleteTagViaJsGrid" access="remote" returnformat="json" output="false" 
			hint="Deletes a tag via the jsGrid.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="tagId" hint="Pass in the tagId" required="yes">
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('EditCategory')>
			
		<cftransaction>
			<!--- Delete the association to the blog table. --->
			<!--- Load the comment entity. --->
			<cfset TagDbObj = entityLoad("Tag", { TagId = arguments.tagId }, "true" )>
			<!--- Remove the blog reference in order to delete this record --->
			<cfset TagDbObj.setBlogRef(javaCast("null",""))>
			<!--- Save it --->
			<cfset EntitySave(TagDbObj)>
		</cftransaction>

		<cftransaction>
			<!--- Now, in a different transaction, delete the record. --->
			<!--- Load the comment entity. --->
			<cfset TagDbObj = entityLoad("Tag", { TagId = arguments.tagId }, "true" )>
			<!--- 2026-10-24: take it off any posts first; the PostTagLookup rows point at it, so the delete failed for one that was in use. --->
			<cfset ormExecuteQuery("DELETE FROM PostTagLookup WHERE TagRef = :ref", { ref = TagDbObj })>
			<!--- Delete it --->
			<cfset EntityDelete(TagDbObj)>
		</cftransaction>
					
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = arguments.tagId />
		<cfelse>
			<cfset thisResponse = serializeJSON( arguments.tagId ) />
		</cfif>
			
		<cfreturn thisResponse>
    	
	</cffunction>
				
	<cffunction name="saveTag" access="remote" returnformat="json" output="false" 
			hint="Saves data from the tag user interfaces.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<!--- If the tagId is passed, the function will update the tag table. Otherwise it is an insertion. --->
		<cfargument name="tagId" type="string" default="" required="false">
		<cfargument name="tag" type="string" required="true">
		<cfargument name="tagAlias" type="string" default="" required="false">
			
		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Set the default response objects. --->
		<cfset response[ "success" ] = false />
		<cfset response[ "tagId" ] = "" />
		<cfset response[ "tag" ] = "" />
			
		<!--- Verify the csrftoken. --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password --->
		<cfset secureFunction('EditPost,EditPage,ReleasePost')>

		<!--- Only admins can update this. --->
		<cfif application.Udf.isLoggedIn()>

			<!--- Validate the data --->
			<cfif not len(tag)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Tag is required</li>">
			</cfif>
			<!--- See if the tag exists. This will return a HQL array --->
			<cfinvoke component="#application.blog.tags#" method="getTag" returnvariable="tagExists">
				<cfinvokeargument name="tag" value="#arguments.tag#">
			</cfinvoke>
			<!--- Raise an error if the tag exists --->
			<cfif arrayLen(tagExists)>
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Tag already exists</li>">
			</cfif>
			<!--- And finally check the tag alias --->
			<cfif len(arguments.tagAlias)>
				<cfinvoke component="#application.blog.tags#" method="getTag" returnvariable="tagAliasExists">
					<cfinvokeargument name="tagAlias" value="#arguments.tagAlias#">
				</cfinvoke>
				<!--- Raise an error if the tag exists --->
				<cfif arrayLen(tagAliasExists)>
					<cfset error = true>
					<cfset errorMessage = errorMessage & "<li>Tag Alias already exists</li>">
				</cfif>
			</cfif>
			
			<cfif not error>
				<!--- Insert or update the comment and return the tagId. --->
				<cfinvoke component="#application.blog.tags#" method="saveTag" returnvariable="tagId">
					<cfinvokeargument name="tag" value="#arguments.tag#">
					<cfinvokeargument name="tagAlias" value="#arguments.tagAlias#">
				</cfinvoke>
				<!--- Set the success response --->
				<cfset response[ "success" ] = true />
				<!--- And send the new or updated tagId and tag --->
				<cfset response[ "tagId" ] = tagId />
				<cfset response[ "tag" ] = arguments.tag />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
			<cfset error = true>
			<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
		</cfif>
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
	</cffunction>

	<cffunction name="savePageCollection" access="remote" returnformat="json" output="false"
			hint="Creates a new Page Collection (pageCollectionId=0, from the New chooser) or updates an existing one's basic fields (from Configure Page Collections).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="pageCollectionId" type="string" default="0" required="false">
		<cfargument name="title" type="string" required="true">
		<cfargument name="description" type="string" default="" required="false">
		<cfargument name="heroImageUrl" type="string" required="false" hint="Omit to keep the current hero image (the Page Collection Detail window's Save Collection omits it - see blog.cfc savePageCollection).">
		<cfargument name="externalUrl" type="string" default="" required="false" hint="When set, this Collection is a pure cross-link - see PageCollection.cfc's own comment on ExternalUrl.">
		<cfargument name="menuOrder" type="string" default="" required="false">
		<cfargument name="showInMenu" type="string" default="" required="false" hint="2026-10-10: true/false - list this collection in the top menu. Blank keeps the current value.">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost')>

		<cfif application.Udf.isLoggedIn()>
			<cfif not len(trim(arguments.title))>
				<cfset response[ "errorMessage" ] = "The title is required.">
			<cfelse>
				<cftry>
					<cfset saveArgs = { menuOrder=arguments.menuOrder, showInMenu=arguments.showInMenu, pageCollectionId=val(arguments.pageCollectionId), title=arguments.title, description=arguments.description, externalUrl=arguments.externalUrl }>
					<cfif isDefined("arguments.heroImageUrl")>
						<cfset saveArgs.heroImageUrl = arguments.heroImageUrl>
					</cfif>
					<cfset newId = application.blog.pageCollections.savePageCollection(argumentCollection=saveArgs)>
					<cfset response[ "success" ] = true />
					<cfset response[ "pageCollectionId" ] = newId />
					<cfcatch type="any">
						<cfset response[ "errorMessage" ] = cfcatch.message>
					</cfcatch>
				</cftry>
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="savePageCollectionHeroGradient" access="remote" returnformat="json" output="false"
			hint="Saves the Hero Gradient (+ optional overlay text/color) picked in gradientEditor.cfm's Insert/Edit Gradient popup, for a Page Collection's hero.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="pageCollectionId" type="string" default="0" required="true">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" default="" required="false">
		<cfargument name="heroOverlayTextColor" type="string" default="" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset application.blog.pageCollections.savePageCollectionHeroGradient(pageCollectionId=val(arguments.pageCollectionId), heroGradient=arguments.heroGradient, heroOverlayText=arguments.heroOverlayText, heroOverlayTextColor=arguments.heroOverlayTextColor)>
				<cfset response[ "success" ] = true />
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="savePostHeroGradient" access="remote" returnformat="json" output="false"
			hint="Saves the Hero Gradient (+ optional overlay text/color/font) picked in gradientEditor.cfm's Insert/Edit Gradient popup, for a Post/Page's enclosure editor.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="0" required="true">
		<cfargument name="heroGradient" type="string" required="true">
		<cfargument name="heroOverlayText" type="string" default="" required="false">
		<cfargument name="heroOverlayTextColor" type="string" default="" required="false">
		<cfargument name="heroOverlayFont" type="string" default="" required="false">
		<cfargument name="heroOverlayFontSize" type="string" default="" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset application.blog.posts.savePostHeroGradient(postId=val(arguments.postId), heroGradient=arguments.heroGradient, keepHeroText=not structKeyExists(form, "heroOverlayText"), heroOverlayText=arguments.heroOverlayText, heroOverlayTextColor=arguments.heroOverlayTextColor, heroOverlayFont=arguments.heroOverlayFont, heroOverlayFontSize=arguments.heroOverlayFontSize)>
				<cfset response[ "success" ] = true />
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="savePostHeroAnimation" access="remote" returnformat="json" output="false"
			hint="Saves the animation effect (+ its JSON options, + optional overlay text/color/font) picked in heroAnimationEditor.cfm's Choose Animation popup, for a Post's own per-post hero override. 2026-10-03: renamed from savePostHeroVanta/vantaEffect/vantaOptions while still dev-only/unmigrated.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="0" required="true">
		<cfargument name="animationEffect" type="string" required="true">
		<cfargument name="animationOptions" type="string" default="" required="false">
		<cfargument name="heroOverlayText" type="string" default="" required="false">
		<cfargument name="heroOverlayTextColor" type="string" default="" required="false">
		<cfargument name="heroOverlayFont" type="string" default="" required="false">
		<cfargument name="heroOverlayFontSize" type="string" default="" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset application.blog.posts.savePostHeroAnimation(postId=val(arguments.postId), animationEffect=arguments.animationEffect, animationOptions=arguments.animationOptions, keepHeroText=not structKeyExists(form, "heroOverlayText"), heroOverlayText=arguments.heroOverlayText, heroOverlayTextColor=arguments.heroOverlayTextColor, heroOverlayFont=arguments.heroOverlayFont, heroOverlayFontSize=arguments.heroOverlayFontSize)>
				<cfset response[ "success" ] = true />
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="deletePageCollection" access="remote" returnformat="json" output="false"
			hint="Explicit owner-triggered delete from Configure Page Collections.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="pageCollectionId" type="string" required="true">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "success" ] = application.blog.pageCollections.deletePageCollection(val(arguments.pageCollectionId)) />
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="setPageCollectionsForPost" access="remote" returnformat="json" output="false"
			hint="Saves the multi-select of which Page Collection(s) a Page belongs to, from the Page editor.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" required="true">
		<cfargument name="pageCollectionIdList" type="string" default="" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "success" ] = application.blog.pageCollections.setPageCollectionsForPost(val(arguments.postId), arguments.pageCollectionIdList) />
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="addPagesToPageCollection" access="remote" returnformat="json" output="false"
			hint="Adds one or more Pages to a Page Collection from the quick-add multiselect in Configure Page Collections - additive only, does not touch any other Collection memberships those Pages already have.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="pageCollectionId" type="string" required="true">
		<cfargument name="postIdList" type="string" default="" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost')>

		<cfif application.Udf.isLoggedIn()>
			<cfif not len(arguments.postIdList)>
				<cfset response[ "errorMessage" ] = "Choose at least one page." />
			<cfelse>
				<cfset response[ "success" ] = application.blog.pageCollections.addPagesToPageCollection(val(arguments.pageCollectionId), arguments.postIdList) />
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="savePageCollectionMemberOrder" access="remote" returnformat="json" output="false"
			hint="Saves a new drag-and-drop member order, from Configure Page Collections.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="pageCollectionId" type="string" required="true">
		<cfargument name="postIdOrderedList" type="string" required="true">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "success" ] = application.blog.pageCollections.savePageCollectionMemberOrder(val(arguments.pageCollectionId), arguments.postIdOrderedList) />
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="savePageCollectionTheme" access="remote" returnformat="json" output="false"
			hint="Sets the theme used to render a Collection's own listing view, from Configure Page Collections.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="pageCollectionId" type="string" required="true">
		<cfargument name="themeRef" type="string" required="true">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "success" ] = application.blog.themes.savePageCollectionTheme(val(arguments.pageCollectionId), val(arguments.themeRef)) />
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="saveHomepageSettings" access="remote" returnformat="json" output="false"
			hint="Saves the Configure Homepage picker - three independently toggled, additive sections.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="homepageShowPages" type="string" default="false" required="false">
		<cfargument name="homepagePageIdList" type="string" default="" required="false" hint="Comma separated, ordered list of PostIds.">
		<cfargument name="homepageShowCollections" type="string" default="false" required="false">
		<cfargument name="homepageCollectionIdList" type="string" default="" required="false" hint="Comma separated, ordered list of PageCollectionIds.">
		<cfargument name="homepageShowBlogPosts" type="string" default="false" required="false">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset saveOk = application.blog.pageCollections.saveHomepageSettings(
				showPages=arguments.homepageShowPages,
				pageIdList=arguments.homepagePageIdList,
				showCollections=arguments.homepageShowCollections,
				collectionIdList=arguments.homepageCollectionIdList,
				showBlogPosts=arguments.homepageShowBlogPosts)>
			<cfif saveOk>
				<cfset response[ "success" ] = true />
			<cfelse>
				<cfset response[ "errorMessage" ] = "Choose at least one page/collection for any section you turned on, and make sure every collection already has at least 2 pages." />
			</cfif>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="saveMenuSettings" access="remote" returnformat="json" output="false"
			hint="Saves the Configure Menu window (2026-10-10, 4.8): the owner's Menu links and the two top menu labels. See blog.cfc's saveMenuSettings.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="linksJson" type="string" default="[]" required="false" hint="JSON array of {label, linkUrl, newWindow}, in display order.">
		<cfargument name="collectionsMenuLabel" type="string" default="" required="false">
		<cfargument name="mobileMenuLabel" type="string" default="" required="false">
		<cfargument name="combineMenus" type="string" default="" required="false" hint="true: Categories and the collections menu are one menu on computers too (2026-10-24).">

		<cfset response = {} />
		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<!--- Same capability as Configure Theme, since the menu is part of the site's look. --->
		<cfset secureFunction('EditTheme')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset menuLinks = deserializeJson(arguments.linksJson)>
				<cfif not isArray(menuLinks)>
					<cfset menuLinks = []>
				</cfif>
				<!--- Saved first: saveMenuSettings clears the cached menus. --->
				<cfif structKeyExists(application, "events")>
					<cfset application.events.setSetting(0, "menuCombined", isBoolean(arguments.combineMenus) and arguments.combineMenus ? "1" : "0")>
				</cfif>
				<cfset saveResult = application.blog.pageCollections.saveMenuSettings(links=menuLinks, collectionsMenuLabel=arguments.collectionsMenuLabel, mobileMenuLabel=arguments.mobileMenuLabel)>
				<cfset response[ "success" ] = saveResult.success />
				<cfset response[ "errorMessage" ] = saveResult.errorMessage />
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The menu could not be saved: " & cfcatch.message />
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn response>
		<cfelse>
			<cfreturn serializeJSON(response)>
		</cfif>
	</cffunction>

	<cffunction name="getUpNextSignature" access="remote" returnformat="json" output="false"
			hint="The admin home's Up next row (5.0, 2026-10-28): the fingerprint of the cards this person would see now (AdminHome.cfc upNextSignature), so the page can redraw them when it changes.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="fresh" type="string" default="false" required="false" hint="true: work it out again now (an admin window was just closed).">
		<cfset var response = { "success": false, "signature": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset response[ "signature" ] = application.blog.getAdminHome().upNextSignature(fresh = isBoolean(arguments.fresh) and arguments.fresh)>
				<cfset response[ "success" ] = true>
				<cfcatch type="any"><cfset response[ "message" ] = cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="hideUpNext" access="remote" returnformat="json" output="false"
			hint="The admin home's Up next row (5.0): hides one suggestion (its x) until something new happens (AdminHome.cfc hide).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="kind" type="string" default="" required="false">
		<cfargument name="signature" type="string" default="" required="false">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif application.Udf.isLoggedIn() and len(arguments.kind)>
			<cfset application.blog.getAdminHome().hide(arguments.kind, arguments.signature)>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getPostRevision" access="remote" returnformat="json" output="false"
			hint="The Revision history window's View and Restore (2026-11-18, PostRevisions.cfc): one revision of a post, its text ready for the editor. Returns { success, kind, when, title, description, alias, body, header, css, javaScript, categories, tags, released }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="" required="false">
		<cfargument name="revisionId" type="string" default="" required="false">
		<cfset var response = { "success": false }>
		<cfset var rev = {}>
		<cfset var body = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and val(arguments.postId) and val(arguments.revisionId)>
			<cfset rev = application.blog.getPostRevisions().get(val(arguments.postId), val(arguments.revisionId))>
			<cfif not structIsEmpty(rev)>
				<!--- The same as Edit Post does with a post's text when it opens (postDetail.cfm). --->
				<cfset body = rev.columns.Body ?: "">
				<cfif len(rev.columns.MoreBody ?: "")><cfset body = body & '<more/> ' & rev.columns.MoreBody></cfif>
				<cfset body = RendererObj.renderCodeForPrism(RendererObj.renderScriptsToTinyMce(body))>
				<cfset response = {
					"success": true, "kind": rev.kind,
					"when": dateFormat(rev.date, "mmm d, yyyy") & " " & timeFormat(rev.date, "h:mm tt"),
					"title": rev.columns.Title ?: "", "description": rev.columns.Description ?: "", "alias": rev.columns.PostAlias ?: "",
					"body": body, "header": rev.columns.PostHeader ?: "", "css": rev.columns.CSS ?: "", "javaScript": rev.columns.JavaScript ?: "",
					"categories": rev.categories, "tags": rev.tags, "released": rev.columns.Released ?: "" }>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="bringBackPost" access="remote" returnformat="json" output="false"
			hint="Deleted posts and pages (window 131, 2026-11-18): brings a deleted post back from the copy kept when it was deleted (PostRevisions.cfc bringBack). Returns { success, postId, message }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="" required="false" hint="The deleted post's old id.">
		<cfset var response = { "success": false, "postId": 0, "message": "" }>
		<cfset var r = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and val(arguments.postId)>
			<cfsetting requesttimeout="300">
			<cftry>
				<cfset r = application.blog.getPostRevisions().bringBack(val(arguments.postId), val(application.blog.users.getUserIdByUserName(session.userName)))>
				<cfset response = { "success": r.success, "postId": r.postId, "message": r.message }>
				<cfcatch type="any">
					<cfset response[ "message" ] = "It couldn't be brought back: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="exportPostPackage" access="remote" returnformat="plain" output="false"
			hint="Edit Post's Download (2026-11-18): one post or page as a Galaxie Blog package (a zip): its text, comments, categories, tags and pictures. Import and Export brings it in on any Galaxie blog.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" type="string" default="" required="false">
		<cfset var made = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfheader statuscode="403">
			<cfreturn "Invalid token">
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif not application.Udf.isLoggedIn() or not val(arguments.postId)>
			<cfheader statuscode="403">
			<cfreturn "Not signed in">
		</cfif>
		<cfsetting requesttimeout="300">
		<cfset made = createObject("component", application.modelsComponentPath & ".BlogPackage").init().exportPackage(val(arguments.postId))>
		<cfheader name="Content-Disposition" value='attachment; filename="#made.fileName#"'>
		<cfcontent type="application/zip" file="#made.path#" deletefile="true">
	</cffunction>

	<cffunction name="autosavePost" access="remote" returnformat="json" output="false"
			hint="Edit Post's autosave (2026-11-18, owner): keeps a crash copy of the title, description and editor content. Never a revision and never the live post (PostAutosave.cfc). Returns { success }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="" required="false">
		<cfargument name="title" type="string" default="" required="false">
		<cfargument name="description" type="string" default="" required="false">
		<cfargument name="body" type="string" default="" required="false" hint="Packed in the browser (bypassScriptProtection).">
		<cfargument name="clientStamp" type="string" default="0" required="false">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and val(arguments.postId)>
			<cfset application.blog.getPostAutosave().save(
				postId = val(arguments.postId),
				userId = val(application.blog.users.getUserIdByUserName(session.userName)),
				title = application.Udf.unpackFromBrowser(arguments.title),
				description = application.Udf.unpackFromBrowser(arguments.description),
				body = application.Udf.unpackFromBrowser(arguments.body),
				clientStamp = isNumeric(arguments.clientStamp) ? arguments.clientStamp : 0)>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="discardPostAutosave" access="remote" returnformat="json" output="false"
			hint="Edit Post's Discard (2026-11-18): deletes this person's autosave of a post. Returns { success }.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="" required="false">
		<cfset var response = { "success": false }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and val(arguments.postId)>
			<cfset application.blog.getPostAutosave().discard(val(arguments.postId), val(application.blog.users.getUserIdByUserName(session.userName)))>
			<cfset response[ "success" ] = true>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<!--- Scenes (2026-10-19, Galaxie 5): the Scenes window (106) and the Scene editor (107). The work is done by
	application.blog.getScenes() (models/Scenes.cfc). --->
	<cffunction name="saveScene" access="remote" returnformat="json" output="false"
			hint="Saves a scene from the Scene editor (window 107), then clears the cached pages of the posts that show it.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="sceneId" default="0" required="false" hint="0 for a new scene.">
		<cfargument name="alias" type="string" default="" required="false" hint="What posts use to show the scene. Only used for a new scene; an existing scene keeps its alias.">
		<cfargument name="active" default="true" required="false">
		<cfargument name="sceneJson" type="string" default="{}" required="false" hint="The scene in the engine's own shape: { name, pageColour, settings, sections: [...] }.">

		<cfset var response = { "success": false, "errorMessage": "", "sceneId": 0 }>
		<cfset var scenes = "">
		<cfset var existing = {}>
		<cfset var sceneAlias = trim(arguments.alias)>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset scenes = application.blog.getScenes()>
				<cfif val(arguments.sceneId) gt 0>
					<cfset existing = scenes.getScene(val(arguments.sceneId))>
					<cfif structIsEmpty(existing)>
						<cfthrow type="GalaxieBlog.Scenes" message="This scene no longer exists.">
					</cfif>
					<cfset sceneAlias = existing.alias>
				<cfelseif not reFind("^[A-Za-z0-9_-]{1,80}$", sceneAlias)>
					<cfthrow type="GalaxieBlog.Scenes" message="The name used in posts can only have letters, numbers, dashes and underscores.">
				<cfelseif scenes.aliasExists(sceneAlias)>
					<cfthrow type="GalaxieBlog.Scenes" message="Another scene already uses the name '#sceneAlias#' in posts. Pick another one.">
				</cfif>
				<cfset response[ "sceneId" ] = scenes.saveScene(sceneAlias, arguments.sceneJson, isBoolean(arguments.active) and arguments.active)>
				<cfset flushWebFormPosts(scenes.getPostIdsUsing(sceneAlias))>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The scene could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="uploadSceneImage" access="remote" returnformat="json" output="false"
			hint="A picture uploaded from the Scene editor (window 107). Returns location and phoneLocation (with {baseUrl} in front, as scenes store them).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<!--- The uploaded file's form field. Declared so strict argument checking accepts it; cffile reads it from the form. --->
		<cfargument name="file" required="false" default="">

		<cfset var response = { "success": false, "errorMessage": "", "location": "", "phoneLocation": "" }>
		<cfset var saved = "">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset saved = application.blog.getScenes().saveUploadedImage("file")>
				<cfset response[ "location" ] = saved.location>
				<cfset response[ "phoneLocation" ] = saved.phoneLocation>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The picture could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getHeroTextPreview" access="remote" returnformat="json" output="false"
			hint="The post's hero text drawn as the post page draws it (Renderer.cfc getHeroTextHtml), for the preview layer over the Hero editor's picture (2026-10-23, owner: the text didn't show there). Returns { success, html }; html is empty when the post has no hero text.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var response = { "success": false, "html": "" }>
		<cfset var heroPost = []>
		<cfset var row = {}>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cfset heroPost = application.blog.posts.getPostByPostId(val(arguments.postId), true, true)>
			<cfif arrayLen(heroPost)>
				<cfset row = heroPost[1]>
				<cfset response[ "html" ] = createObject("component", application.rendererComponentPath).getHeroTextHtml(text = row["HeroOverlayText"] ?: "",
					subText = row["HeroOverlaySubText"] ?: "", color = row["HeroOverlayTextColor"] ?: "", font = row["HeroOverlayFont"] ?: "",
					size = row["HeroOverlayFontSize"] ?: "", sizePhone = row["HeroOverlayFontSizePhone"] ?: "", shadow = row["HeroOverlayShadow"] ?: "",
					shadowColor = row["HeroOverlayShadowColor"] ?: "", glowColor = row["HeroOverlayGlowColor"] ?: "",
					glowOpacity = row["HeroOverlayGlowOpacity"] ?: "", glowSoftness = row["HeroOverlayGlowSoftness"] ?: "")>
				<cfset response[ "success" ] = true>
			</cfif>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getCoverImageReminder" access="remote" returnformat="json" output="false"
			hint="Whether to remind the owner to add a Hero Cover Image after a save (5.03, owner 11-02): the post's hero is a kind that Google and the social sites can't use as its picture (a scene, a video, a map, a carousel, a gradient or an animation), and there is no cover image or share picture set. kind names the hero, eg. 'a scene'.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var response = { "success": false, "needed": false, "kind": "", "unusedCover": false }>
		<cfset var hero = {}>
		<cfset var post = {}>
		<cfset var rows = []>
		<cfset var value = function (key) { return structKeyExists(post, key) and not isNull(post[key]) ? trim(toString(post[key])) : ""; }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId) and val(arguments.postId) gt 0>
			<cftry>
				<cfset rows = application.blog.posts.getPostByPostId(val(arguments.postId), true, true)>
				<cfif arrayLen(rows)>
					<cfset post = rows[1]>
					<!--- From Hero.cfc (2026-11-06, the hero pipeline). Nothing to share but the theme's logo: remind. The hero is a picture and
					the post still has a cover, which nothing uses then (11-05, owner): the page offers to remove it (removeHeroCoverImage). --->
					<cfset hero = application.blog.getHeroes().getHero(post)>
					<cfif hero.sharePictureSource eq "none" and hero.kind neq "none">
						<cfset response[ "kind" ] = hero.kind eq "movingHero" ? "a moving hero" : (hero.kind eq "scene" ? "a scene" : application.blog.getHeroes().describe(hero.kind))>
						<cfset response[ "needed" ] = true>
					<cfelseif len(hero.coverUrl) and hero.sharePictureSource eq "heroPicture">
						<cfset response[ "unusedCover" ] = true>
					</cfif>
				</cfif>
				<cfset response[ "success" ] = true>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getHeroSummary" access="remote" returnformat="json" output="false"
			hint="The line under the post editor's Hero button (2026-10-20): the post's scene and hero text, eg. 'Scene: Delicate Arch'. Empty when it has neither.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var response = { "success": false, "summary": "" }>
		<cfset var sceneAlias = "">
		<cfset var sceneList = "">
		<cfset var sceneName = "">
		<cfset var heroPost = []>
		<cfset var heroText = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cftry>
				<cfset sceneAlias = application.blog.getScenes().getPostScene(val(arguments.postId))>
				<cfif len(sceneAlias)>
					<cfset sceneList = application.blog.getScenes().listScenes()>
					<cfloop query="sceneList"><cfif sceneList.Alias eq sceneAlias><cfset sceneName = sceneList.Name></cfif></cfloop>
				</cfif>
				<cfset heroPost = application.blog.posts.getPostByPostId(val(arguments.postId), true, true)>
				<cfif arrayLen(heroPost) and structKeyExists(heroPost[1], "HeroOverlayText") and not isNull(heroPost[1]["HeroOverlayText"])>
					<cfset heroText = trim(reReplace(toString(heroPost[1]["HeroOverlayText"]), "<[^>]*>", "", "all"))>
				</cfif>
				<cfif len(sceneAlias)>
					<cfset response[ "summary" ] = "Scene: " & (len(sceneName) ? sceneName : sceneAlias)>
				<cfelseif len(heroText)>
					<cfset response[ "summary" ] = "Hero text: " & left(heroText, 60) & (len(heroText) gt 60 ? "..." : "")>
				</cfif>
				<cfset response[ "success" ] = true>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="setPostScene" access="remote" returnformat="json" output="false"
			hint="Shows a scene at the top of a post, or none (an empty alias), from the post's Scene window (108). Changes only the scene line of the post's header, then clears the post's cached page.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfargument name="alias" type="string" default="" required="false">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cftry>
				<cfset application.blog.getScenes().setPostScene(val(arguments.postId), arguments.alias)>
				<cfset flushWebFormPosts([val(arguments.postId)])>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The scene could not be set: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="savePostHeroParallax" access="remote" returnformat="json" output="false"
			hint="The Hero editor's Parallax hero panel (2026-10-25): makes or changes the post's own parallax hero (Scenes.cfc usePostHeroParallax) - starter is a ready-made picture's key, or 'photo' for the post's own picture - or, with remove=true, takes it off the post. Clears the post's cached page.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfargument name="starter" type="string" default="" required="false">
		<cfargument name="heading" type="string" default="" required="false">
		<cfargument name="line" type="string" default="" required="false">
		<cfargument name="align" type="string" default="center" required="false">
		<cfargument name="textPosition" type="string" default="" required="false">
		<cfargument name="remove" type="string" default="false" required="false">
		<cfargument name="ending" type="string" default="" required="false">
		<!--- The heading's look (11-04, the Moving hero wizard): see Scenes.cfc usePostHeroParallax. --->
		<cfargument name="color" type="string" default="" required="false">
		<cfargument name="font" type="string" default="" required="false">
		<cfargument name="fontSize" type="string" default="" required="false">
		<cfargument name="fontSizePhone" type="string" default="" required="false">
		<cfargument name="shadow" type="string" default="" required="false">
		<cfargument name="shadowColor" type="string" default="" required="false">
		<cfargument name="glowColor" type="string" default="" required="false">
		<cfargument name="glowOpacity" type="string" default="" required="false">
		<cfargument name="glowSoftness" type="string" default="" required="false">
		<cfargument name="textMotion" type="string" default="" required="false">
		<cfset var response = { "success": false, "errorMessage": "", "sceneId": 0, "clearedVideo": false }>
		<cfset var heroPost = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cftry>
				<cfif isBoolean(arguments.remove) and arguments.remove>
					<cfset application.blog.getScenes().setPostScene(val(arguments.postId), "")>
				<cfelse>
					<cfset application.blog.getScenes().usePostHeroParallax(postId = val(arguments.postId), starter = arguments.starter, heading = arguments.heading,
						line = arguments.line, align = arguments.align, textPosition = arguments.textPosition, ending = arguments.ending,
						color = arguments.color, font = arguments.font, fontSize = arguments.fontSize, fontSizePhone = arguments.fontSizePhone, shadow = arguments.shadow, shadowColor = arguments.shadowColor,
						glowColor = arguments.glowColor, glowOpacity = arguments.glowOpacity, glowSoftness = arguments.glowSoftness, textMotion = arguments.textMotion)>
					<cfset response[ "sceneId" ] = application.blog.getScenes().getSceneIdByAlias("post-hero-" & val(arguments.postId))>
					<!--- Last hero wins (blog.cfc applyLastHeroWins): a moving hero takes the place of every other hero, and the hero text comes
					off (the moving hero has its own heading; the window starts from the old text). clearedVideo (kept for the Moving hero
					window) is true when anything came off, so the Hero window's preview is redrawn. --->
					<cftransaction>
						<cfset heroPost = entityLoad("Post", { postId = val(arguments.postId) }, true)>
						<cfif not isNull(heroPost) and application.blog.posts.applyLastHeroWins(heroPost, "movingHero")>
							<cfset entitySave(heroPost)>
							<cfset response[ "clearedVideo" ] = true>
						</cfif>
					</cftransaction>
					<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
				</cfif>
				<cfset flushWebFormPosts([val(arguments.postId)])>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The moving hero could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getHeroPictures" access="remote" returnformat="json" output="false"
			hint="For Edit picture (11-05): heroPicture is the hero's picture when the hero is a picture (no scene, map or carousel), coverPicture the Hero Cover Image; either is empty when there is none.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var response = { "success": false, "heroPicture": "", "coverPicture": "" }>
		<cfset var hero = {}>
		<cfset var rows = []>
		<cfset var post = {}>
		<cfset var value = function (key) { return structKeyExists(post, key) and not isNull(post[key]) ? trim(toString(post[key])) : ""; }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId) and val(arguments.postId) gt 0>
			<cftry>
				<cfset rows = application.blog.posts.getPostByPostId(val(arguments.postId), true, true)>
				<cfif arrayLen(rows)>
					<cfset post = rows[1]>
					<!--- The hero's picture only when the hero is a picture (Hero.cfc, 2026-11-06). --->
					<cfset hero = application.blog.getHeroes().getHero(post)>
					<cfif hero.kind eq "picture"><cfset response[ "heroPicture" ] = hero.heroPictureUrl></cfif>
					<cfset response[ "coverPicture" ] = value("HeroCoverImageUrl")>
				</cfif>
				<cfset response[ "success" ] = true>
				<cfcatch type="any"></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="removeHeroCoverImage" access="remote" returnformat="json" output="false"
			hint="Takes the Hero Cover Image off a post (11-05, owner: deleting the picture in the Cover window did nothing). The picture's files stay; cards and sharing go back to the hero picture, a video's cover, or the theme's logo.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and val(arguments.postId) gt 0>
			<cftry>
				<cfset application.blog.posts.savePostHeroCoverImage(postId = val(arguments.postId), heroCoverImageUrl = "")>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The cover could not be removed: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="removePostHero" access="remote" returnformat="json" output="false"
			hint="The Hero window's Remove hero button (11-04): takes whatever hero the post has off it - picture, video, carousel, map, gradient, animation or its moving hero. A full-page scene, the cover and the hero text stay. Nothing is deleted from the media library.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var post = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isValid("integer", arguments.postId)>
			<cftry>
				<cftransaction>
					<cfset post = entityLoad("Post", { postId = val(arguments.postId) }, true)>
					<cfif isNull(post)><cfthrow type="GalaxieBlog.Hero" message="This post no longer exists."></cfif>
					<!--- The same fields savePostHeroGradient clears to make a gradient the only hero (blog.cfc). --->
					<cfset post.setEnclosureMedia(javaCast("null",""))>
					<cfset post.setEnclosureMap(javaCast("null",""))>
					<cfset post.setEnclosureCarousel(javaCast("null",""))>
					<cfset post.setHeroGradient("")>
					<cfset post.setHeroAnimationEffect("")>
					<cfset post.setHeroAnimationOptions("")>
					<cfset entitySave(post)>
				</cftransaction>
				<!--- The post's own moving hero only; a full-page scene is taken off in the Scene editor. --->
				<cfif application.blog.getScenes().getPostScene(val(arguments.postId)) eq "post-hero-" & val(arguments.postId)>
					<cfset application.blog.getScenes().setPostScene(val(arguments.postId), "")>
				</cfif>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Hero" ? cfcatch.message : "The hero could not be removed: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="savePostHeroText" access="remote" returnformat="json" output="false"
			hint="The text over a post's image, gradient or animated hero, from the Hero text window (109, 2026-10-19, Galaxie 5). Anything out of range is dropped rather than refused: an unknown color or shadow becomes empty (the default), a size is kept between 12 and 120 px.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" default="0" required="true">
		<cfargument name="heading" type="string" default="" required="false">
		<cfargument name="subText" type="string" default="" required="false">
		<cfargument name="colour" type="string" default="" required="false">
		<cfargument name="font" type="string" default="" required="false">
		<cfargument name="size" type="string" default="" required="false">
		<cfargument name="sizePhone" type="string" default="" required="false">
		<cfargument name="shadow" type="string" default="" required="false">
		<cfargument name="shadowColour" type="string" default="" required="false">
		<cfargument name="glowColour" type="string" default="" required="false" hint="Empty for no glow.">
		<cfargument name="glowOpacity" type="string" default="" required="false" hint="10 to 100 (percent).">
		<cfargument name="glowSoftness" type="string" default="" required="false" hint="4 to 60 (px).">
		<!--- No heroStyle (2026-10-24): the style is chosen in the Hero editor (savePostHeroStyle below), so saving the text leaves it alone. --->

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var heroText = {}>
		<cfset var colourPattern = "^##[0-9A-Fa-f]{3,8}$">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cfset heroText = {
				heading = left(trim(arguments.heading), 500),
				subText = left(trim(arguments.subText), 500),
				colour = reFind(colourPattern, arguments.colour) ? arguments.colour : "",
				font = left(trim(arguments.font), 100),
				size = isNumeric(arguments.size) ? toString(min(max(int(arguments.size), 12), 120)) : "",
				sizePhone = isNumeric(arguments.sizePhone) ? toString(min(max(int(arguments.sizePhone), 12), 120)) : "",
				shadow = listFind("none,soft,strong,glow", arguments.shadow) ? arguments.shadow : "",
				shadowColour = reFind(colourPattern, arguments.shadowColour) ? arguments.shadowColour : "",
				glowColour = reFind(colourPattern, arguments.glowColour) ? arguments.glowColour : "",
				glowOpacity = isNumeric(arguments.glowOpacity) ? toString(min(max(int(arguments.glowOpacity), 10), 100)) : "",
				glowSoftness = isNumeric(arguments.glowSoftness) ? toString(min(max(int(arguments.glowSoftness), 4), 60)) : ""
			}>
			<cftry>
				<cfset application.blog.posts.savePostHeroText(val(arguments.postId), heroText)>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.HeroText" ? cfcatch.message : "The hero text could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="savePostHeroStyle" access="remote" returnformat="json" output="false"
			hint="A post's hero style from the style cards in the Hero editor (2026-10-24; it was in the Hero text window, but it is the whole hero's style): classic, held, band or magazine, or empty for the blog's choice. Saved on click.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="" required="true">
		<cfargument name="heroStyle" type="string" default="" required="false">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cftry>
				<cfset application.blog.posts.savePostHeroStyle(val(arguments.postId), listFind("classic,held,band,magazine,parallax", arguments.heroStyle) ? arguments.heroStyle : "")>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.HeroText" ? cfcatch.message : "The hero style could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="savePostHeroTextMotion" access="remote" returnformat="json" output="false"
			hint="How a post's hero heading moves in a scene style (5.03, 11-06, owner), from the Hero style window: slideIn, words, letters or still, or empty for the default (rises and fades as the page scrolls). Saved on change.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" default="" required="true">
		<cfargument name="textMotion" type="string" default="" required="false">
		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>
		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.postId)>
			<cftry>
				<cfset application.blog.posts.savePostHeroTextMotion(val(arguments.postId), listFind("slideIn,slideInStay,slideInOut,words,letters,still", arguments.textMotion) ? arguments.textMotion : "")>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.HeroText" ? cfcatch.message : "How the heading moves could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveSceneSettings" access="remote" returnformat="json" output="false"
			hint="Blog-wide scene settings from the Scenes window (106): where the animation library is loaded from ('cdn' or 'local'). Clears the cached pages of the posts that show scenes, as they carry this choice.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="librarySource" type="string" default="cdn" required="false">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var scenes = "">
		<cfset var list = "">
		<cfset var postIds = []>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset scenes = application.blog.getScenes()>
				<cfset scenes.setSetting("librarySource", arguments.librarySource eq "local" ? "local" : "cdn")>
				<cfset list = scenes.listScenes()>
				<cfloop query="list">
					<cfset arrayAppend(postIds, scenes.getPostIdsUsing(list.Alias), true)>
				</cfloop>
				<cfset flushWebFormPosts(postIds)>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The setting could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveSceneTemplate" access="remote" returnformat="json" output="false"
			hint="Keeps the scene open in the Scene editor (107) as one of the owner's own ready-made scenes, for the New scene gallery.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="name" type="string" default="" required="false">
		<cfargument name="description" type="string" default="" required="false">
		<cfargument name="sceneJson" type="string" default="{}" required="false">
		<cfargument name="templateId" default="0" required="false" hint="11-07: an existing one to change; 0 adds a new one.">

		<cfset var response = { "success": false, "errorMessage": "", "templateId": 0 }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset response[ "templateId" ] = application.blog.getScenes().saveTemplate(arguments.name, arguments.description, arguments.sceneJson, val(arguments.templateId))>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The ready-made scene could not be saved: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteSceneTemplate" access="remote" returnformat="json" output="false" hint="Removes one of the owner's own ready-made scenes from the New scene gallery.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="templateId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.templateId)>
			<cftry>
				<cfset application.blog.getScenes().deleteTemplate(val(arguments.templateId))>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The ready-made scene could not be removed: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="deleteScene" access="remote" returnformat="json" output="false" hint="Deletes a scene (Scenes window 106). Posts that showed it show nothing in its place.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="sceneId" default="0" required="true">

		<cfset var response = { "success": false, "errorMessage": "" }>
		<cfset var scene = {}>

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn() and isNumeric(arguments.sceneId)>
			<cftry>
				<cfset scene = application.blog.getScenes().getScene(val(arguments.sceneId))>
				<cfif not structIsEmpty(scene)>
					<cfset application.blog.getScenes().deleteScene(val(arguments.sceneId))>
					<cfset flushWebFormPosts(application.blog.getScenes().getPostIdsUsing(scene.alias))>
				</cfif>
				<cfset response[ "success" ] = true>
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "The scene could not be deleted: " & cfcatch.message>
				</cfcatch>
			</cftry>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="getAndDismissPendingDissolveNotices" access="remote" returnformat="json" output="false"
			hint="Called once when the admin UI loads. Returns and dismisses any queued Page Collection dissolve notices.">
		<cfargument name="csrfToken" type="string" default="" required="true">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset info = application.blog.pageCollections.getAndDismissPendingDissolveNotices()>
		<cfelse>
			<cfset info = {hasNotice=false, message=""}>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn info>
		<cfelse>
			<cfreturn serializeJSON(info)>
		</cfif>
	</cffunction>

	<cffunction name="getPageCollectionsForGrid" access="remote" returnformat="json" output="false"
			hint="Returns a json array/object to populate the Configure Page Collections grid (Kendo or jsGrid) - same shape convention as getPostsForGrid/getCategoriesForGrid.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="gridType" required="no" default="kendo" hint="Either kendo or jsGrid">
		<!--- Not used for filtering (this grid filters client-side only) - declared purely so jsGrid's own field-based filter query params don't trip CF's strict argument matching (same issue/fix as getPostsForGrid's blogSortDate argument). --->
		<cfargument name="title" required="no" default="">
		<cfargument name="description" required="no" default="">
		<cfargument name="status" required="no" default="">
		<cfargument name="created" required="no" default="">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost,ReleasePost')>

		<cfset Data = application.blog.pageCollections.getPageCollectionsForGrid()>

		<cfinvoke component="#jsonArray#" method="convertHqlQuery2JsonStruct" returnvariable="jsonString">
			<cfinvokeargument name="hqlQueryObj" value="#Data#">
			<cfinvokeargument name="includeTotal" value="false">
			<cfinvokeargument name="overRideTotal" value="false">
			<cfinvokeargument name="newTotal" value="">
			<cfif arguments.gridType eq 'jsGrid'>
				<cfinvokeargument name="includeDataHandle" value="true">
				<cfinvokeargument name="dataHandleName" value="data">
			<cfelse>
				<cfinvokeargument name="includeDataHandle" value="false">
				<cfinvokeargument name="dataHandleName" value="">
			</cfif>
			<cfif application.serverProduct eq 'Lucee'>
				<cfinvokeargument name="serializeData" value="false">
			</cfif>
		</cfinvoke>

		<cfreturn jsonString>
	</cffunction>

	<cffunction name="getScheduledReleaseInfo" access="remote" returnformat="json" output="false"
			hint="Returns whether a post has a pending scheduled release, for the Schedule Release window.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" required="true">

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset info = application.blog.posts.getScheduledReleaseInfo(arguments.postId)>
		<cfelse>
			<cfset info = {scheduled=false, startDate="", startTime=""}>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn info>
		<cfelse>
			<cfreturn serializeJSON(info)>
		</cfif>
	</cffunction>

	<cffunction name="scheduleRelease" access="remote" returnformat="json" output="false"
			hint="Sets a post's Date Posted to a future date/time and schedules it to release itself then, from the Schedule Release window.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" required="true">
		<cfargument name="releaseDate" type="string" required="true">
		<cfargument name="releaseTime" type="string" required="true">

		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cftry>
				<cfset releaseDateTime = createDateTime(
					year(arguments.releaseDate), month(arguments.releaseDate), day(arguments.releaseDate),
					listFirst(arguments.releaseTime, ":"), listGetAt(arguments.releaseTime, 2, ":"), 0)>
				<cfset scheduleResult = application.blog.posts.scheduleRelease(postId=arguments.postId, releaseDateTime=releaseDateTime)>
				<cfset response[ "success" ] = scheduleResult.success />
				<cfset response[ "errorMessage" ] = scheduleResult.errorMessage />
				<cfcatch type="any">
					<cfset response[ "errorMessage" ] = "<ul><li>" & cfcatch.message & "</li></ul>" />
				</cfcatch>
			</cftry>
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul><li>Not logged on</li></ul>" />
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
		<cfreturn thisResponse>
	</cffunction>

	<cffunction name="cancelScheduledRelease" access="remote" returnformat="json" output="false"
			hint="Cancels a post's pending scheduled release, from the Schedule Release window.">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="postId" type="string" required="true">

		<cfset response[ "success" ] = false />
		<cfset response[ "errorMessage" ] = "" />

		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AddPost,EditPost,ReleasePost')>

		<cfif application.Udf.isLoggedIn()>
			<cfset response[ "success" ] = application.blog.posts.cancelScheduledRelease(arguments.postId) />
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul><li>Not logged on</li></ul>" />
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
		<cfreturn thisResponse>
	</cffunction>
						
	<!--- ********************************************************************************************************************
		The shop's admin windows (2026-10-21): Products (111), a product (112), Orders (113) and an order (114). The work is
		done by application.shop (models/Shop.cfc), which checks everything again. Same capability as Forms and Bookings,
		since orders hold buyers' names, emails and addresses.
	********************************************************************************************************************* --->

	<cffunction name="getAdminNote" access="remote" returnformat="json" output="false" hint="The private note on a post, product, order and the like, for a window that switches records (the Themes window).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="kind" type="string" default="" required="false">
		<cfargument name="itemId" default="0" required="false">
		<cfset var response = { "note": "", "updatedBy": "", "updated": "" }>
		<cfset var found = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif application.Udf.isLoggedIn() and application.blog.getAdminNotes().isKind(arguments.kind)>
			<cfset found = application.blog.getAdminNotes().getNote(arguments.kind, val(arguments.itemId))>
			<cfset response = { "note": found.note, "updatedBy": found.updatedBy, "updated": found.updated }>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

	<cffunction name="saveAdminNote" access="remote" returnformat="json" output="false" hint="Saves the private note on a post, product, order and the like (admin/adminInterface/adminNotes.cfm, 2026-10-22).">
		<cfargument name="csrfToken" type="string" default="" required="true">
		<cfargument name="kind" type="string" default="" required="false">
		<cfargument name="itemId" default="0" required="false">
		<cfargument name="note" type="string" default="" required="false">
		<cfset var response = { "success": false, "errorMessage": "", "updatedBy": "", "updated": "" }>
		<cfset var saved = "">
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
		</cfif>
		<cfif application.Udf.isLoggedIn() and application.blog.getAdminNotes().isKind(arguments.kind) and val(arguments.itemId) gt 0>
			<cftry>
				<cfset saved = application.blog.getAdminNotes().saveNote(arguments.kind, val(arguments.itemId), arguments.note, session.userName ?: "")>
				<cfset response[ "success" ] = true>
				<cfset response[ "updatedBy" ] = saved.updatedBy>
				<cfset response[ "updated" ] = saved.updated>
				<cfcatch type="any"><cfset response[ "errorMessage" ] = "The note could not be saved: " & cfcatch.message></cfcatch>
			</cftry>
		</cfif>
		<cfif application.serverProduct eq 'Lucee'><cfreturn response><cfelse><cfreturn serializeJSON(response)></cfif>
	</cffunction>

</cfcomponent>
	
