// 2026-11-22: converted from tags to script (no change in what it does).
component displayName="Posts" extends="ApiBase" output="false" hint="Posts and pages: saving, the post grids, categories and tags, the hero, cover and scene, page collections, the homepage and menu settings, revisions, autosave, scheduled releases and admin notes. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {

				
	// ******************************************************************************************************
		// Kendo Dropdowns
	// *******************************************************************************************************
					
	remote function getCategoriesForDropdown(
		parentCategory="false",
		childCategory="false",
		csrfToken="",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the categories dropdown." {
			
		// Get the categories, don't use the cached values.
		Data = application.blog.categories.getCategories(false);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		local.invokeArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
				
	remote function getTagsForDropdown(
		required any csrfToken="",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the tags dropdown." {
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');
			
		// Get the categories, don't use the cached values.
		Data = application.blog.tags.getTags(false);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		local.invokeArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
			
	// Related posts dropdown
	remote function getRelatedPostsForDropdown(
		required any csrfToken="",
		postId="",
		// Unused argument needed to prevent a bug after CF2023 Update 14
		_="" hint="This is required when there is an error on the server when Kendo UI automatically appends a '_' with a string to the URL when calling a remote method. This behavior is typical with the Kendo dropdowns, but it causes a bug that this solves with CF 2023 update 14."
	) returnformat="json" output="false" hint="Returns a json array to populate the related posts dropdown." {
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');
			
		// Get the related posts, don't  use the cached values.
		Data = application.blog.posts.getRelatedPosts(postId=arguments.postId);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		local.invokeArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
				
	remote function getPostsTitleAndId(
		required any csrfToken=""
	) returnformat="json" output="false" hint="Returns a json array of all of the posts title and id to populate the related posts dropdown." {
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');
			
		// Get the related posts, even ones that are not yet released
		Data = application.blog.posts.getPostsTitleAndId(released=false);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		local.invokeArgs["includeDataHandle"] = "false";
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
				
	// ****************************************************************************************************
		// Post Grid functions
	// ******************************************************************************************************

	remote function getPostsForGrid(
		required any csrfToken="",
		required any gridType="kendo" hint="Either Kendo or jsGrid",
		required any showPages="false",
		required any showBlogPosts="true",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		fullName="" hint="Changed from user to fix a Post Grid error",
		alias="",
		title="",
		description="",
		body="",
		moreBody="",
		released="",
		datePosted="" hint="Changed from posted to fix a Post Grid error",
		// This is not used as a logical argument, however, with strict argument matching after CF 2023 update 14, the grid will send this variable to the cfc and cause an error.
		blogSortDate="" hint="Added argument to fix a Post Grid error. This argument does nothing but it is needed after June 2025"
	) returnformat="json" output="false" hint="Returns a json array to populate the recent comments grid." {
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AddPost,EditPost,ReleasePost');	
			
		local.invokeArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		// We always want to show removed posts on this grid
		local.invokeArgs["showRemovedPosts"] = "true";
		if (arguments.fullName neq '') {
			local.invokeArgs["user"] = arguments.fullName;
		}
		if (arguments.alias neq '') {
			local.invokeArgs["alias"] = arguments.alias;
		}
		if (arguments.title neq '') {
			local.invokeArgs["title"] = arguments.title;
		}
		if (arguments.description neq '') {
			local.invokeArgs["description"] = arguments.description;
		}
		if (arguments.body neq '') {
			local.invokeArgs["body"] = arguments.body;
		}
		if (arguments.moreBody neq '') {
			local.invokeArgs["moreBody"] = arguments.moreBody;
		}
		if (arguments.datePosted neq '') {
			local.invokeArgs["posted"] = arguments.datePosted;
		}
		local.invokeArgs["showPages"] = arguments.showPages;
		local.invokeArgs["showBlogPosts"] = arguments.showBlogPosts;
		local.invokeArgs["released"] = arguments.released;
		Data = application.blog.posts.getPosts(argumentCollection = local.invokeArgs);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.invokeArgs["overRideTotal"] = "false";
		local.invokeArgs["newTotal"] = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.invokeArgs["includeDataHandle"] = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.invokeArgs["dataHandleName"] = "data";
		} else {
			local.invokeArgs["includeDataHandle"] = "false";
			local.invokeArgs["dataHandleName"] = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
				
	remote function updatePostViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		// Note: when using the Kendo grid, the incoming string arguments will be like so:
		// models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]
		string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification.",
		emailSubscriber="true" hint="Determines whether to email the subscribers"
	) returnformat="json" output="false" hint="Updates the released column from the post grid." {
			
		local.releasedPostIds = [];
		// IndexNow (2026-12-09): each row's state before the change, so a release or unrelease from the grid is sent too.
		local.indexNowStates = {};
		response[ "promptToEmailSubscriber" ] = false;
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');

		/* Remove the models in the string */ 
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);
		/* Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid. */ 

		transaction {
			// Loop thru the struct.
			for (i in thisStruct) {
				// We are only looking for the CommentId. If we were editing other fields, use the column name and extract them. Note: some of the variables may not come thru if they are empty. Use error catching here to catch and continue processing if there is an error.
				param name="postId" default="" type="any";
				param name="released" default="" type="any";
				try {
					// Get the selected values of the fields
					postId = i['postId'];
					released = i['released'];
				} catch (any cfcatch) {
					error = "one of the variables was not defined.";
				}

				// Update the database.
				// Load the post entity.
				PostDbObj = entityLoad("Post", { PostId = postId }, "true" );
				if (application.blog.getIndexNow().isOn()) {
					local.indexNowStates[postId] = application.blog.getIndexNow().snapshot(postId);
				}
				// Set the approved column
				PostDbObj.setReleased( "#released#" );
				// Save it
				EntitySave(PostDbObj);
				response[ "postId" ] = postId;
				if (released) {
					arrayAppend(local.releasedPostIds, postId);
				}

			}

		}

		// IndexNow (2026-12-09): the grid didn't tell the search engines; the post editor's save does.
		for (local.indexNowPostId in local.indexNowStates) {
			application.blog.getIndexNow().changed(local.indexNowPostId, local.indexNowStates[local.indexNowPostId]);
		}

		// Send email if a post was just released. This read arguments.released and arguments.postId, which this function doesn't have, so
		// every save from the Posts and Pages grids failed and was undone (2026-12-02).
		if (arguments.emailSubscriber) {
			for (local.releasedPostId in local.releasedPostIds) {
				// Determine if this is eligible for emailing.
				promptToEmailToSubscribers = application.blog.posts.promptToEmailToSubscribers(postId=local.releasedPostId);
				if (promptToEmailToSubscribers and application.blog.getReleasedPostEmailMode() eq "auto") {
					// Blog Options, Subscriber Email is set to send automatically (2026-10-12): email it now instead of asking.
					application.blog.posts.sendPostEmailToSubscribers(postId=local.releasedPostId);
					response[ "emailSent" ] = true;
				} else if (promptToEmailToSubscribers) {
					// Send a response indicating that the client should raise a yes/no dialog and ask if the subscribers should be emeiled.
					response[ "promptToEmailSubscriber" ] = true;
					response[ "postId" ] = local.releasedPostId;
				}
			}
		}
					
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
		// Send the response back to the client.
    	return thisResponse;
		
	}
			
	remote function updatePostViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required numeric postId hint="Pass in the postId",
		required boolean released hint="Is this post released?",
		emailSubscriber="true" hint="Determines whether to email the subscribers"
	) returnformat="json" output="false" hint="Updates the post via the jsGrid." {
			
		response[ "promptToEmailSubscriber" ] = false;
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');

		// IndexNow (2026-12-09): the state before the change, so a release or unrelease from the grid is sent too.
		local.indexNowState = application.blog.getIndexNow().isOn() ? application.blog.getIndexNow().snapshot(arguments.postId) : {};

		transaction {

			// Update the database.
			// Load the entity.
			PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
			// Set the released column
			PostDbObj.setReleased( "#arguments.released#" );
			// Save it
			EntitySave(PostDbObj);

		}

		if (not structIsEmpty(local.indexNowState)) {
			application.blog.getIndexNow().changed(arguments.postId, local.indexNowState);
		}
				
		// Send email if the post was just released.
		if (arguments.released and emailSubscriber) {
			// Determine if this is eligible for emailing.
			promptToEmailToSubscribers = application.blog.posts.promptToEmailToSubscribers(postId=arguments.postId);
			if (promptToEmailToSubscribers and application.blog.getReleasedPostEmailMode() eq "auto") {
				// Blog Options, Subscriber Email is set to send automatically (2026-10-12): email it now instead of asking.
				application.blog.posts.sendPostEmailToSubscribers(postId=arguments.postId);
				response[ "emailSent" ] = true;
			} else if (promptToEmailToSubscribers) {
				// Send a response indicating that the client should raise a yes/no dialog and ask if the subscribers should be emeiled.
				response[ "promptToEmailSubscriber" ] = true;
			}
		}

		/* Send back the postId */	
		response[ "postId" ] = arguments.postId;
		
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
		// Send the response back to the client.
    	return thisResponse;
		
	}
				
	remote function removePostViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		// Note: when using the Kendo grid, the incoming string arguments will be like so:
		// models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Removes a post using the kendo grid." {
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');

		/* Remove the models in the string */ 
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		local.indexNowStates = {};

		transaction {
			/* Now that we have a clean array of structures, loop thru the array and get to the underlying values that were sent in the grid. */ 
			// Loop thru the struct.
			for (i in thisStruct) {
				// Extract the needed fields. Note: some of the variables may not come thru if they are empty. Use error catching here to catch and continue processing if there is an error.
				param name="postId" default="" type="any";
				try {
					// Get the selected values of the fields
					postId = i['postId'];
					released = i['removed'];
				} catch (any cfcatch) {
					error = "one of the variables was not defined.";
				}

				// Update the database.
				// Load the entity.
				// postId is the loop's value from the grid row. arguments.postId does not exist in this function, so using it made the lookup fail and nothing was removed.
				PostDbObj = entityLoad("Post", { PostId = postId }, "true" );
				// IndexNow (2026-12-09): where it was, if it was live, so the search engines drop it.
				if (application.blog.getIndexNow().isOn()) {
					local.indexNowStates[postId] = application.blog.getIndexNow().snapshot(postId);
				}
				// Set the remove column to true
				PostDbObj.setRemove(1);
				// Save it
				EntitySave(PostDbObj);
				// Clear the blog's cached post listings and pages, the same way the post editor's own save and delete do. The cfcache flush below does not clear them.
				application.blog.flushGalaxieCache(type='post', postId='#postId#', relatedPostIdList='#application.blog.posts.getRelatedPostIdList(postId)#');

			}

		}
					
		// IndexNow (2026-12-09): the grid didn't tell the search engines; the post editor's delete does.
		for (local.indexNowPostId in local.indexNowStates) {
			application.blog.getIndexNow().changed(local.indexNowPostId, local.indexNowStates[local.indexNowPostId]);
		}

		// flush the cache
		cfcache(action="flush");
								
    	jsonString = []; // '{"data":null}',
    	
		return jsonString;
	}
				
	remote function removePostViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required any postId hint="Pass in the postId"
	) returnformat="json" output="false" hint="Removes a post via the jsGrid." {
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('ReleasePost');
			
		// IndexNow (2026-12-09): where it was, if it was live, so the search engines drop it.
		local.indexNowState = application.blog.getIndexNow().isOn() ? application.blog.getIndexNow().snapshot(arguments.postId) : {};

		transaction {

			// Update the database.
			// Load the entity.
			PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
			// Set the remove column to true
			PostDbObj.setRemove(1);
			// Save it
			EntitySave(PostDbObj);

		}

		if (not structIsEmpty(local.indexNowState)) {
			application.blog.getIndexNow().changed(arguments.postId, local.indexNowState);
		}

		// flush the cache
		cfcache(action="flush");
					
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = arguments.postId;
		} else {
			thisResponse = serializeJSON( arguments.postId );
		}
    	
		return thisResponse;
	}
				
	// ****************************************************************************************************
		// Post functions
	// ******************************************************************************************************
				
	remote function insertNewPost(
		required string csrfToken="",
		required string postType="blogPost",
		string postAlias="",
		required string datePosted,
		required string timePosted,
		required string author="" hint="This will be the userId of the author",
		required string title="",
		required string description="",
		string readAccess="" hint="Who can read it: empty = everyone, members, or groups:,1,4,. Checked as in savePost, so a mistake never opens a post."
	) returnformat="json" output="false" hint="Saves data from the admin user interfaces." {
		
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(postType)) {
				error = true;
				errorMessage = errorMessage & "<li>Post type is required</li>";
			}
			if (not len(datePosted)) {
				error = true;
				errorMessage = errorMessage & "<li>Date posted is required</li>";
			}
			if (not len(timePosted)) {
				error = true;
				errorMessage = errorMessage & "<li>Time posted is required</li>";
			}
			if (not len(author)) {
				error = true;
				errorMessage = errorMessage & "<li>Author is required</li>";
			}
			if (not len(title)) {
				error = true;
				errorMessage = errorMessage & "<li>Title is required</li>";
			}
			if (not len(description)) {
				error = true;
				errorMessage = errorMessage & "<li>Description is required</li>";
			}
			// See if the title exists
			postTitle = application.blog.posts.getPostTitle(arguments.title);
				
			if (len(postTitle)) {
				error = true;
				errorMessage = errorMessage & "<li>Title already exists</li>";
			}
			
			if (not error) {
					
				// Save the data
				postId = application.blog.posts.insertNewPost(
					postType = arguments.postType,
					datePosted = arguments.datePosted,
					timePosted = arguments.timePosted,
					author = arguments.author,
					title = arguments.title,
					description = arguments.description
				);
				// Not for everyone: kept with the new post.
				if (len(trim(arguments.readAccess))) {
					application.blog.posts.savePostReadAccess(val(postId), structKeyExists(application, 'members') ? application.members.normalizeReadAccess(arguments.readAccess) : 'members');
				}
				
				// Set the success response
				response[ "success" ] = true;
				// And send the new or updated postId
				response[ "postId" ] = postId;
			} else {
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
				
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
			
	}
	
	remote function savePost(
		required any csrfToken="",
		// If the postId is passed, the function will update the post table. Otherwise it is an insertion.
		string postId="",
		string postType="blogPost",
		string postAlias="",
		string datePosted,
		string timePosted,
		string blogSortDate,
		string blogSortDateChanged,
		string author="" hint="This will be the userId of the author",
		string title="",
		string changeTitleAndLink="false",
		required string description="",
		string themeId="0",
		string jsonLd="" hint="A Json Ld string",
		required string post="" hint="The contents of the post",
		// Media (images, video or maps). There is either zero of one of these send in for an enclosure
		string imageMediaId="" hint="Send the mediaId of the image",
		string videoMediaId="" hint="The video's mediaId",
		string mapId="" hint="The mapId",
		string postCategories="" hint="This can have 0 or more items",
		string postTags="" hint="This can have 0 or more items",
		string pageCollectionIdList="" hint="Which Page Collection(s) this Page belongs to - only meaningful when the post is a Page.",
		string relatedPosts="" hint="This can have 0 or more items",
		boolean released="true",
		boolean allowComment="true",
		boolean promote="false",
		boolean displayOnRss="true",
		string readAccess="(unchanged)" hint="Who can read it (2026-11-19, members-only step 1): empty = everyone, members = signed-in members. Anything else is saved as members, so a mistake never opens a post; left out, the post keeps what it has.",
		boolean remove="false",
		string redirectUrl="",
		string redirectType="",
		emailSubscriber="true" hint="Determines whether to email the subscribers",
		restoredFrom="" hint="Set when the text came from the Revision history window's Restore (2026-11-18): the revision is kept as Restored."
	) returnformat="json" output="false" hint="Saves data from the admin user interfaces." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		// The postContent may not be defined when using a cfinclude
		param name="postContent" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(datePosted)) {
				error = true;
				errorMessage = errorMessage & "<li>Date posted is required</li>";
			}
			if (not len(timePosted)) {
				error = true;
				errorMessage = errorMessage & "<li>Time posted is required</li>";
			}
			if (not len(author)) {
				error = true;
				errorMessage = errorMessage & "<li>Author is required</li>";
			}
			if (not len(title)) {
				error = true;
				errorMessage = errorMessage & "<li>Title is required</li>";
			}
			if (not len(description)) {
				error = true;
				errorMessage = errorMessage & "<li>Description is required</li>";
			}
			// Get the post header to determine if we should display an error if there is not a post. A post may not be available when there is a cfinclude in the post header ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) .
			getPost = application.blog.posts.getPostByPostId(arguments.postId,true,true);
			postHeader = getPost[1]["PostHeader"];
			// Raise an error if the post content is not sent and there is no cfinclude in the post header column
			if (not len(arguments.post) and not len(postHeader)) {
				error = true;
				errorMessage = errorMessage & "<li>Post is required</li>";
			}
					
			// *************************** Format the post content. ***************************
			// Remove special tags that we changed to bypass Global Script Protection- this removes any <attachScript tags and replaces them with <script as well as handling css and meta tags the same way.
			arguments.post = StringUtilsObj.sanitizeStrForDb(arguments.post);
					
			// Render the more tag if it has &lt; and &gt; or comments surrounding it.
			arguments.post = RendererObj.renderMoreTagFromTinyMce(arguments.post);
					
			// When we are viewing a gallery in the tinymce editor, we are looking at a prepared gallery that has iFrames in order for tinymce to show the galleries correctly. However, we want to strip the iframes out and generate new gallery code from the database. The following function will take care of this and return the proper HTML code prior to inserting the post into the database. Note: the post may not be sent in when using a cfinclude or other directive.
			// A post can be empty when its header shows a scene (the scene is the whole post, 2026-11-08).
			postContent = "";
			if (len(arguments.post)) {
				postContent = createObject("component", application.jsoupComponentPath).removeGalleryIframes(
					post = arguments.post
				);
			}
			// &lt;cfoutput>removeGalleryIframes: #postContent#&lt;/cfoutput>
			
			if (not error) {
					
				// Save the data
				// Revision history (2026-11-18): a post with no revisions yet is kept as it was before this save, as Original.
				application.blog.getPostRevisions().keepOriginal(val(arguments.postId));
				local.invokeArgs = {};
				if (len(arguments.postId)) {
					local.invokeArgs["postId"] = arguments.postId;
				}
				local.invokeArgs["postType"] = arguments.postType;
				local.invokeArgs["datePosted"] = arguments.datePosted;
				local.invokeArgs["timePosted"] = arguments.timePosted;
				local.invokeArgs["blogSortDate"] = arguments.blogSortDate;
				local.invokeArgs["blogSortDateChanged"] = arguments.blogSortDateChanged;
				local.invokeArgs["author"] = arguments.author;
				local.invokeArgs["title"] = arguments.title;
				local.invokeArgs["changeTitleAndLink"] = arguments.changeTitleAndLink;
				// The post alias is dependent upon the title.
				local.invokeArgs["postAlias"] = postAlias;
				local.invokeArgs["description"] = arguments.description;
				local.invokeArgs["themeId"] = arguments.themeId;
				local.invokeArgs["jsonLd"] = arguments.jsonLd;
				local.invokeArgs["post"] = postContent;
				local.invokeArgs["imageMediaId"] = arguments.imageMediaId;
				local.invokeArgs["videoMediaId"] = arguments.videoMediaId;
				local.invokeArgs["mapId"] = arguments.mapId;
				local.invokeArgs["postCategories"] = arguments.postCategories;
				local.invokeArgs["postTags"] = arguments.postTags;
				local.invokeArgs["pageCollectionIdList"] = arguments.pageCollectionIdList;
				local.invokeArgs["relatedPosts"] = arguments.relatedPosts;
				local.invokeArgs["released"] = arguments.released;
				local.invokeArgs["allowComment"] = arguments.allowComment;
				local.invokeArgs["promote"] = arguments.promote;
				local.invokeArgs["displayOnRss"] = arguments.displayOnRss;
				local.invokeArgs["readAccess"] = arguments.readAccess eq '(unchanged)' ? '(unchanged)' : (structKeyExists(application, 'members') ? application.members.normalizeReadAccess(arguments.readAccess) : (len(trim(arguments.readAccess)) ? 'members' : ''));
				local.invokeArgs["remove"] = arguments.remove;
				local.invokeArgs["redirectUrl"] = arguments.redirectUrl;
				local.invokeArgs["redirectType"] = arguments.redirectType;
				local.invokeArgs["emailSubscriber"] = arguments.emailSubscriber;
				postId = application.blog.posts.savePost(argumentCollection = local.invokeArgs);

				// Set the success response
				response[ "success" ] = true;
				// And send the new or updated postId
				response[ "postId" ] = postId;
				// Saved, so this person's autosave of it is no longer needed (2026-11-18, PostAutosave.cfc).
				try {
					application.blog.getPostAutosave().discard(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)));
				} catch (any cfcatch) {}
				// Revision history (2026-11-18, PostRevisions.cfc): the post as it is after this save.
				application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)), len(arguments.restoredFrom) ? "Restored" : "");
				// Whether it's on the homepage now (2026-10-21): the editor says so when a post or page is first released.
				try {
					response[ "frontPage" ] = application.blog.pageCollections.getFrontPageStatus(val(postId));
				} catch (any cfcatch) { response[ "frontPage" ] = {}; }
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
				
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
	
	}
				
	remote function savePostHeader(
		required any csrfToken="",
		// If the postId is passed, the function will update the post table. Otherwise it is an insertion.
		string postId="",
		string postHeader=""
	) returnformat="json" output="false" hint="Saves data to the Post.PostHeader column. Used for cfincludes and directives." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {
			
			if (not error) {
					
				// Save the data
				application.blog.getPostRevisions().keepOriginal(val(arguments.postId));
				postId = application.blog.posts.savePostHeader(
					postId = arguments.postId,
					// Decoded first (2026-12-06): the window sends it as galaxie64: and base64 (bypassScriptProtection), and it was saved that way, so no directive in it worked.
					postHeader = application.Udf.unpackFromBrowser(arguments.postHeader)
				);
				
				// Set the success response
				response[ "success" ] = true;
				// Revision history (2026-11-18).
				application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)));
				// And send the new or updated postId
				response[ "postId" ] = postId;
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
	}
				
	remote function savePostCss(
		required any csrfToken="",
		// If the postId is passed, the function will update the post table. Otherwise it is an insertion.
		string postId="",
		string postCss=""
	) returnformat="json" output="false" hint="Saves data to the Post.Css column." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {
			
			if (not error) {
					
				// Save the data
				application.blog.getPostRevisions().keepOriginal(val(arguments.postId));
				postId = application.blog.posts.savePostCss(
					postId = arguments.postId,
					postCss = application.Udf.unpackFromBrowser(arguments.postCss)
				);
				
				// Set the success response
				response[ "success" ] = true;
				// Revision history (2026-11-18).
				application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)));
				// And send the new or updated postId
				response[ "postId" ] = postId;
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
	}
				
	remote function savePostJavaScript(
		required any csrfToken="",
		// If the postId is passed, the function will update the post table. Otherwise it is an insertion.
		string postId="",
		string postJavaScript=""
	) returnformat="json" output="false" hint="Saves data to the Post.JavaScript column." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {
			
			if (not error) {
					
				// Save the data
				application.blog.getPostRevisions().keepOriginal(val(arguments.postId));
				postId = application.blog.posts.savePostJavaScript(
					postId = arguments.postId,
					// Decoded first (2026-12-06): the Post JavaScript window sends it as galaxie64: and base64 (bypassScriptProtection).
					postJavaScript = application.Udf.unpackFromBrowser(arguments.postJavaScript)
				);
				
				// Set the success response
				response[ "success" ] = true;
				// Revision history (2026-11-18).
				application.blog.getPostRevisions().record(val(postId), val(application.blog.users.getUserIdByUserName(session.userName)));
				// And send the new or updated postId
				response[ "postId" ] = postId;
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
	}
				
	remote function savePostAlias(
		required any csrfToken="",
		// If the postId is passed, the function will update the post table. Otherwise it is an insertion.
		required string postId="",
		required string postAlias=""
	) returnformat="json" output="false" hint="Saves data from the admin user interfaces." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(arguments.postAlias)) {
				error = true;
				errorMessage = errorMessage & "<li>Alias is required</li>";
			}
					
			currentPostAlias = application.blog.posts.getPostAlias(arguments.postAlias);
				
			if (len(currentPostAlias)) {
				error = true;
				errorMessage = errorMessage & "<li>Alias already exists</li>";
			}
			// A page at a page collection's address would hide the collection (2026-12-08). Blog posts have their own dated addresses.
			local.aliasPostDbObj = entityLoadByPK("Post", val(arguments.postId));
			if (not isNull(local.aliasPostDbObj) and isBoolean(local.aliasPostDbObj.getIsPage() ?: "") and local.aliasPostDbObj.getIsPage() and application.blog.isAliasUsedByPageCollection(arguments.postAlias)) {
				error = true;
				errorMessage = errorMessage & "<li>A page collection already uses this address</li>";
			}
			
			if (not error) {
					
				// Save the data
				postId = application.blog.posts.savePostAlias(
					postId = arguments.postId,
					postAlias = arguments.postAlias
				);
				
				// Set the success response
				response[ "success" ] = true;
				// Send the post alias that was sent for debugging purposes
				response[ "postAlias" ] = arguments.postAlias;
				// And send the new or updated postId
				response[ "postId" ] = arguments.postId;
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
	}
				
	remote function deletePost(
		required any csrfToken="",
		string postId=""
	) returnformat="json" output="false" hint="Permenantly removes a post from the system" {
		
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {
					
			// Delete it
			postId = application.blog.posts.deletePost(
				postId = arguments.postId
			);

			// Set the success response
			response[ "success" ] = true;
			// And send a boolean value
			response[ "sucess" ] = 1;
						
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
    
    	// Send the response back to the client.
    	return thisResponse;
	}
				
	// ****************************************************************************************************
		// Category Grid Functions
	// ******************************************************************************************************
				
	remote function getCategoriesForGrid(
		required any csrfToken="",
		required any gridType="kendo" hint="Either Kendo or jsGrid",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		categoryAlias="",
		category="",
		date="",
		// This is not used as a logical argument, however, with strict argument matching after CF 2023 update 14, the grid will send the extra variables to the cfc and cause an error.
		postCount=""
	) returnformat="json" output="false" hint="Returns a json array to populate the categories grid." {
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditCategory,AddPost,EditPost,ReleasePost');	
			
		local.invokeArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.category neq '') {
			local.invokeArgs["category"] = arguments.category;
		}
		if (arguments.categoryAlias neq '') {
			local.invokeArgs["alias"] = arguments.categoryAlias;
		}
		if (arguments.date neq '') {
			local.invokeArgs["date"] = arguments.date;
		}
		Data = application.blog.categories.getCategoriesForGrid(argumentCollection = local.invokeArgs);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.invokeArgs["overRideTotal"] = "false";
		local.invokeArgs["newTotal"] = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.invokeArgs["includeDataHandle"] = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.invokeArgs["dataHandleName"] = "data";
		} else {
			local.invokeArgs["includeDataHandle"] = "false";
			local.invokeArgs["dataHandleName"] = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
				
	remote function updateCategoryViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required numeric categoryId,
		numeric parentCategoryId="0",
		required string category,
		required string categoryAlias
	) returnformat="json" output="false" hint="Updates the category via the jsGrid." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			error = true;
			errorMessage = errorMessage & "<li>Invalid token</li>";
		}
			
		// See if the category and category alias already exist before proceeding.
		getCategory = application.blog.categories.getCategory(
			parentCategoryId = arguments.parentCategoryId,
			category = arguments.category
		);
		getCategoryAlias = application.blog.categories.getCategory(
			parentCategoryId = arguments.parentCategoryId,
			categoryAlias = arguments.categoryAlias
		);
			
		// Validate the data
		if (arrayLen(getCategory) and getCategory[1]["CategoryId"] neq arguments.categoryId) {
			error = true;
			errorMessage = errorMessage & "<li>Category already exists</li>";
		}
		if (arrayLen(getCategoryAlias) and getCategoryAlias[1]["CategoryAlias"] neq arguments.categoryAlias) {
			error = true;
			errorMessage = errorMessage & "<li>Category Alias already exists</li>";
		}
			
		if (not error) {
			
			// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
			secureFunction('editCategory');

			transaction {

				// Update the database.
				// Load the category entity.
				CategoryDbObj = entityLoad("Category", { CategoryId = arguments.categoryId }, "true" );
				// Set the category and alias
				CategoryDbObj.setCategory( arguments.category );
				CategoryDbObj.setCategoryAlias( arguments.categoryAlias );
				// Save it
				EntitySave(CategoryDbObj);

			}

			// For the jsGrid, we need to return: updatedItem: 1 (ie the categoryid)
			response[ "success" ] = true;
			response[ "categoryId" ] = arguments.categoryId;
		
		} else { // &lt;cfif application.Udf.isLoggedIn()>
			response[ "success" ] = false;
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
			
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
			
		return thisResponse;
		
	}
				
	remote function deleteCategoryViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		// Note: when using the Kendo grid, the incoming string arguments will be like so:
		// models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Returns a json array to populate the comments grid." {
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost,ReleasePost');

		/* Remove the models in the string */ 
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		/* 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a category from the Kendo grid never worked. Each row now goes through deleteCategoryViaJsGrid,
		which the jsGrid has always used. */
		for (i in thisStruct) {
			if (structKeyExists(i, "CategoryId") and isNumeric(i["CategoryId"])) {
				deleteCategoryViaJsGrid(csrfToken=arguments.csrfToken, categoryId=i["CategoryId"]);
			}
		}
								
    	jsonString = []; // '{"data":null}',
    	
		return jsonString;
	}
				
	remote function deleteCategoryViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required any categoryId hint="Pass in the categoryId"
	) returnformat="json" output="false" hint="Deletes a comment via the jsGrid." {
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditCategory');
			
		transaction {
			// Delete the association to the blog table.
			// Load the comment entity.
			CategoryDbObj = entityLoad("Category", { CategoryId = arguments.categoryId }, "true" );
			// Remove the blog reference in order to delete this record
			CategoryDbObj.setBlogRef(javaCast("null",""));
			// Save it
			EntitySave(CategoryDbObj);
		}

		transaction {
			// Now, in a different transaction, delete the record.
			// Load the comment entity.
			CategoryDbObj = entityLoad("Category", { CategoryId = arguments.categoryId }, "true" );
			// 2026-10-24: take it off any posts first; the PostCategoryLookup rows point at it, so the delete failed for one that was in use.
			ormExecuteQuery("DELETE FROM PostCategoryLookup WHERE CategoryRef = :ref", { ref = CategoryDbObj });
			// Delete it
			EntityDelete(CategoryDbObj);
		}
					
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = arguments.categoryId;
		} else {
			thisResponse = serializeJSON( arguments.categoryId );
		}
			
		return thisResponse;
    	
	}
							
	// ****************************************************************************************************
		// Category functions
	// ******************************************************************************************************
				
	remote function saveCategory(
		required string csrfToken="",
		// If the categoryId is passed, the function will update the category table. Otherwise it is an insertion.
		string categoryId="",
		string parentCategoryId="0",
		required string category,
		string CategoryAlias=""
	) returnformat="json" output="false" hint="Saves data from the comment user interfaces." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
		
		// Set the default response objects.
  		response[ "success" ] = false;
    	response[ "errorMessage" ] = "";
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,EditPage,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(category)) {
				error = true;
				errorMessage = errorMessage & "<li>Category is required</li>";
			}
			// See if the category exists. There is an sipmlified categoryExists function in blog.cfc, however, we want to use this one as we are querying by the parent category. This will return a HQL array
			categoryExists = application.blog.categories.getCategory(
				parentCategoryId = arguments.parentCategoryId,
				category = arguments.category
			);
			// Raise an error if the category exists
			if (arrayLen(categoryExists)) {
				error = true;
				errorMessage = errorMessage & "<li>Category already exists</li>";
			}
			// And finally check the category alias
			if (len(arguments.categoryAlias)) {
				categoryAliasExists = application.blog.categories.getCategory(
					parentCategoryId = arguments.parentCategoryId,
					categoryAlias = arguments.categoryAlias
				);
				// Raise an error if the category exists
				if (arrayLen(categoryAliasExists)) {
					error = true;
					errorMessage = errorMessage & "<li>Category Allias already exists</li>";
				}
			}
			
			if (not error) {
				// Insert or update the comment and return the categoryId.
				categoryId = application.blog.categories.saveCategory(
					parentCategoryId = arguments.parentCategoryId,
					category = arguments.category,
					categoryAlias = arguments.categoryAlias
				);
				// Set the success response
				response[ "success" ] = true;
				// And send the new or updated categoryId
				response[ "categoryId" ] = categoryId;
				response[ "parentCategoryRef" ] = arguments.parentCategoryId;
				response[ "category" ] = arguments.category;
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
			
		return thisResponse;
	}
				
	// ****************************************************************************************************
		// Tag Grid Functions
	// ******************************************************************************************************
				
	remote function getTagsForGrid(
		required any csrfToken="",
		required any gridType="kendo" hint="Either Kendo or jsGrid",
		// Arguments that may be supplied by the client jsGrid when filters are in place. These arguments are passed through the URL.
		tagAlias="" hint="Changed this from alias to solve errors after a CF update in June 2025",
		tag="",
		date="",
		// This is not used as a logical argument, however, with strict argument matching after CF 2023 update 14, the grid will send the postcount variable to the cfc and cause an error.
		postCount="" hint="New unused argument needed after June 2025"
	) returnformat="json" output="false" hint="Returns a json array to populate the categories grid." {
			
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditCategory,AddPost,EditPost,ReleasePost');	
			
		local.invokeArgs = {};
		// Note: the following options are used on the open source jsGrid. The Kendo commercial grid has client side filtering and these are not used.
		if (arguments.tag neq '') {
			local.invokeArgs["tag"] = arguments.tag;
		}
		if (arguments.TagAlias neq '') {
			local.invokeArgs["alias"] = arguments.TagAlias;
		}
		Data = application.blog.tags.getTagsForGrid(argumentCollection = local.invokeArgs);
		
		// Return the data as a json object.
		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		// When we use server side paging, we need to override the total and specify a new total which is the sum of the entire query.
		local.invokeArgs["overRideTotal"] = "false";
		local.invokeArgs["newTotal"] = "";
		// The Kendo grid is not using the data handle, the jsGrid does.
		if (gridType eq 'jsGrid') {
			// The includeDataHandle is used when the format is json (or jsonp), however, the data handle is not included when you want to make a javascript object embedded in the page.
			local.invokeArgs["includeDataHandle"] = "true";
			// If the data handle is not used, this can be left blank. If you are going to use a service on the cfc, typically, the value would be 'data'.
			local.invokeArgs["dataHandleName"] = "data";
		} else {
			local.invokeArgs["includeDataHandle"] = "false";
			local.invokeArgs["dataHandleName"] = "";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);
		
		// Return the json string.
		return jsonString;
    
	}
				
	remote function updateTagViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required numeric tagId,
		required string tag,
		required string tagAlias
	) returnformat="json" output="false" hint="Updates the tag via the jsGrid." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			error = true;
			errorMessage = errorMessage & "<li>Invalid token</li>";
		}
			
		// See if the tag and tag alias already exist before proceeding.
		getTag = application.blog.tags.getTag(
			tag = arguments.tag
		);
		getTagAlias = application.blog.tags.getTag(
			tagAlias = arguments.tagAlias
		);
			
		// Validate the data
		if (arrayLen(getTag) and getTag[1]["TagId"] neq arguments.tagId) {
			error = true;
			errorMessage = errorMessage & "<li>Tag already exists</li>";
		}
		if (arrayLen(getTagAlias) and getTagAlias[1]["TagAlias"] neq arguments.tagAlias) {
			error = true;
			errorMessage = errorMessage & "<li>Tag Alias already exists</li>";
		}
			
		if (not error) {
			
			// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
			secureFunction('editCategory');

			transaction {

				// Update the database.
				// Load the tag entity.
				TagDbObj = entityLoad("Tag", { TagId = arguments.tagId }, "true" );
				// Set the tag and alias
				TagDbObj.setTag( arguments.tag );
				TagDbObj.setTagAlias( arguments.tagAlias );
				// Save it
				EntitySave(TagDbObj);

			}

			// For the jsGrid, we need to return: updatedItem: 1 (ie the tagId)
			response[ "success" ] = true;
			response[ "tagId" ] = arguments.tagId;
		
		} else { // &lt;cfif application.Udf.isLoggedIn()>
			response[ "success" ] = false;
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
			
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
			
		return thisResponse;
		
	}
				
	remote function deleteTagViaKendoGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		// Note: when using the Kendo grid, the incoming string arguments will be like so:
		// models: [{"Hide":false,"PostUuid":"23B17AD3-B14A-1408-C282B3B6C49B0AC0","Comment":"test 3","UserName":null,"Approved":true,"Promote":false,"Subscribe":false,"Remove":false,"CommenterWebsite":"http://www.gregoryalexander.com","PostTitle":"test","PostId":13,"DatePosted":"August, 25 2020 23:44:00","Spam":false,"CommentId":32,"CommentUuid":"9F051589-CF87-E1AF-D2505B6B468293C4","CommenterFullName":"Gregory Alexander","CommenterEmail":"pat@example.com","Moderated":false,"PostAlias":"test"}]
		required string models="" hint="This argument is bound to the model of the kendo grid. The models is a json string that is sent to this function via ajax whenever a change has been made to the grid. Query kendo grid model or look at the comments in this function for clarification."
	) returnformat="json" output="false" hint="Returns a json array to populate the tags grid." {
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditComment,EditPost,ReleasePost');

		/* Remove the models in the string */ 
		thisStr = replaceNoCase(models, 'models=', '', 'one');
		// Decode the string and make it into an array
		thisStr = urlDecode(thisStr);
		// Use the deserialize function to get at the underlying data.
		thisStruct = deserializeJson(thisStr, false);

		/* 2026-10-24: this used to be a copy of the comments grid's version (it loaded a Comment by CommentId, or flagged a
		column nothing reads), so deleting a tag from the Kendo grid never worked. Each row now goes through deleteTagViaJsGrid,
		which the jsGrid has always used. */
		for (i in thisStruct) {
			if (structKeyExists(i, "TagId") and isNumeric(i["TagId"])) {
				deleteTagViaJsGrid(csrfToken=arguments.csrfToken, tagId=i["TagId"]);
			}
		}
								
    	jsonString = []; // '{"data":null}',
    	
		return jsonString;
	}
				
	remote function deleteTagViaJsGrid(
		required any csrfToken="" hint="Pass in the csrfToken",
		required any tagId hint="Pass in the tagId"
	) returnformat="json" output="false" hint="Deletes a tag via the jsGrid." {
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('EditCategory');
			
		transaction {
			// Delete the association to the blog table.
			// Load the comment entity.
			TagDbObj = entityLoad("Tag", { TagId = arguments.tagId }, "true" );
			// Remove the blog reference in order to delete this record
			TagDbObj.setBlogRef(javaCast("null",""));
			// Save it
			EntitySave(TagDbObj);
		}

		transaction {
			// Now, in a different transaction, delete the record.
			// Load the comment entity.
			TagDbObj = entityLoad("Tag", { TagId = arguments.tagId }, "true" );
			// 2026-10-24: take it off any posts first; the PostTagLookup rows point at it, so the delete failed for one that was in use.
			ormExecuteQuery("DELETE FROM PostTagLookup WHERE TagRef = :ref", { ref = TagDbObj });
			// Delete it
			EntityDelete(TagDbObj);
		}
					
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = arguments.tagId;
		} else {
			thisResponse = serializeJSON( arguments.tagId );
		}
			
		return thisResponse;
    	
	}
				
	remote function saveTag(
		required string csrfToken="",
		// If the tagId is passed, the function will update the tag table. Otherwise it is an insertion.
		string tagId="",
		required string tag,
		string tagAlias=""
	) returnformat="json" output="false" hint="Saves data from the tag user interfaces." {
			
		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";
			
		// Set the default response objects.
		response[ "success" ] = false;
		response[ "tagId" ] = "";
		response[ "tag" ] = "";
			
		// Verify the csrftoken.
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			// Set the response
			response = "Invalid token";
			// Return it
			if (application.serverProduct eq 'Lucee') {
				// Do not serialize the response
				return response;
			} else {
				// Serialize the response
				serializedResponse = serializeJSON( response );
				// Send the response back to the client.
				return serializedResponse;
			}	
			// Abort the process if the token is not validated.
			abort;
		}
			
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in. Note: the user can edit their own profile when a new user is required to change their password
		secureFunction('EditPost,EditPage,ReleasePost');

		// Only admins can update this.
		if (application.Udf.isLoggedIn()) {

			// Validate the data
			if (not len(tag)) {
				error = true;
				errorMessage = errorMessage & "<li>Tag is required</li>";
			}
			// See if the tag exists. This will return a HQL array
			tagExists = application.blog.tags.getTag(
				tag = arguments.tag
			);
			// Raise an error if the tag exists
			if (arrayLen(tagExists)) {
				error = true;
				errorMessage = errorMessage & "<li>Tag already exists</li>";
			}
			// And finally check the tag alias
			if (len(arguments.tagAlias)) {
				tagAliasExists = application.blog.tags.getTag(
					tagAlias = arguments.tagAlias
				);
				// Raise an error if the tag exists
				if (arrayLen(tagAliasExists)) {
					error = true;
					errorMessage = errorMessage & "<li>Tag Alias already exists</li>";
				}
			}
			
			if (not error) {
				// Insert or update the comment and return the tagId.
				tagId = application.blog.tags.saveTag(
					tag = arguments.tag,
					tagAlias = arguments.tagAlias
				);
				// Set the success response
				response[ "success" ] = true;
				// And send the new or updated tagId and tag
				response[ "tagId" ] = tagId;
				response[ "tag" ] = arguments.tag;
			} // &lt;cfif not error>
		} else { /* &lt;cfif application.Udf.isLoggedIn()> */	
			error = true;
			errorMessage = errorMessage & "<li>Not logged on</li>";	
		} // &lt;cfif application.Udf.isLoggedIn()>
		
		// Prepare the default response objects
		if (error) {
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
		}
		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
			
		return thisResponse;
	}

	remote function savePageCollection(
		required string csrfToken="",
		string pageCollectionId="0",
		required string title,
		string description="",
		string heroImageUrl hint="Omit to keep the current hero image (the Page Collection Detail window's Save Collection omits it - see blog.cfc savePageCollection).",
		string externalUrl="" hint="When set, this Collection is a pure cross-link - see PageCollection.cfc's own comment on ExternalUrl.",
		string menuOrder="",
		string showInMenu="" hint="2026-10-10: true/false - list this collection in the top menu. Blank keeps the current value."
	) returnformat="json" output="false" hint="Creates a new Page Collection (pageCollectionId=0, from the New chooser) or updates an existing one's basic fields (from Configure Page Collections)." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost');

		if (application.Udf.isLoggedIn()) {
			if (not len(trim(arguments.title))) {
				response[ "errorMessage" ] = "The title is required.";
			} else {
				try {
					saveArgs = { menuOrder=arguments.menuOrder, showInMenu=arguments.showInMenu, pageCollectionId=val(arguments.pageCollectionId), title=arguments.title, description=arguments.description, externalUrl=arguments.externalUrl };
					if (isDefined("arguments.heroImageUrl")) {
						saveArgs.heroImageUrl = arguments.heroImageUrl;
					}
					newId = application.blog.pageCollections.savePageCollection(argumentCollection=saveArgs);
					response[ "success" ] = true;
					response[ "pageCollectionId" ] = newId;
				} catch (any cfcatch) {
					response[ "errorMessage" ] = cfcatch.message;
				}
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function savePageCollectionHeroGradient(
		required string csrfToken="",
		required string pageCollectionId="0",
		required string heroGradient,
		string heroOverlayText="",
		string heroOverlayTextColor=""
	) returnformat="json" output="false" hint="Saves the Hero Gradient (+ optional overlay text/color) picked in gradientEditor.cfm's Insert/Edit Gradient popup, for a Page Collection's hero." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost');

		if (application.Udf.isLoggedIn()) {
			try {
				application.blog.pageCollections.savePageCollectionHeroGradient(pageCollectionId=val(arguments.pageCollectionId), heroGradient=arguments.heroGradient, heroOverlayText=arguments.heroOverlayText, heroOverlayTextColor=arguments.heroOverlayTextColor);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function savePostHeroGradient(
		required string csrfToken="",
		required string postId="0",
		required string heroGradient,
		string heroOverlayText="",
		string heroOverlayTextColor="",
		string heroOverlayFont="",
		string heroOverlayFontSize=""
	) returnformat="json" output="false" hint="Saves the Hero Gradient (+ optional overlay text/color/font) picked in gradientEditor.cfm's Insert/Edit Gradient popup, for a Post/Page's enclosure editor." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost');

		if (application.Udf.isLoggedIn()) {
			try {
				application.blog.posts.savePostHeroGradient(postId=val(arguments.postId), heroGradient=arguments.heroGradient, keepHeroText=not structKeyExists(form, "heroOverlayText"), heroOverlayText=arguments.heroOverlayText, heroOverlayTextColor=arguments.heroOverlayTextColor, heroOverlayFont=arguments.heroOverlayFont, heroOverlayFontSize=arguments.heroOverlayFontSize);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function savePostHeroAnimation(
		required string csrfToken="",
		required string postId="0",
		required string animationEffect,
		string animationOptions="",
		string heroOverlayText="",
		string heroOverlayTextColor="",
		string heroOverlayFont="",
		string heroOverlayFontSize=""
	) returnformat="json" output="false" hint="Saves the animation effect (+ its JSON options, + optional overlay text/color/font) picked in heroAnimationEditor.cfm's Choose Animation popup, for a Post's own per-post hero override. 2026-10-03: renamed from savePostHeroVanta/vantaEffect/vantaOptions while still dev-only/unmigrated." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost');

		if (application.Udf.isLoggedIn()) {
			try {
				application.blog.posts.savePostHeroAnimation(postId=val(arguments.postId), animationEffect=arguments.animationEffect, animationOptions=arguments.animationOptions, keepHeroText=not structKeyExists(form, "heroOverlayText"), heroOverlayText=arguments.heroOverlayText, heroOverlayTextColor=arguments.heroOverlayTextColor, heroOverlayFont=arguments.heroOverlayFont, heroOverlayFontSize=arguments.heroOverlayFontSize);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function deletePageCollection(
		required string csrfToken="",
		required string pageCollectionId
	) returnformat="json" output="false" hint="Explicit owner-triggered delete from Configure Page Collections." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			response[ "success" ] = application.blog.pageCollections.deletePageCollection(val(arguments.pageCollectionId));
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function setPageCollectionsForPost(
		required string csrfToken="",
		required string postId,
		string pageCollectionIdList=""
	) returnformat="json" output="false" hint="Saves the multi-select of which Page Collection(s) a Page belongs to, from the Page editor." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost');

		if (application.Udf.isLoggedIn()) {
			response[ "success" ] = application.blog.pageCollections.setPageCollectionsForPost(val(arguments.postId), arguments.pageCollectionIdList);
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function addPagesToPageCollection(
		required string csrfToken="",
		required string pageCollectionId,
		string postIdList=""
	) returnformat="json" output="false" hint="Adds one or more Pages to a Page Collection from the quick-add multiselect in Configure Page Collections - additive only, does not touch any other Collection memberships those Pages already have." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost');

		if (application.Udf.isLoggedIn()) {
			if (not len(arguments.postIdList)) {
				response[ "errorMessage" ] = "Choose at least one page.";
			} else {
				response[ "success" ] = application.blog.pageCollections.addPagesToPageCollection(val(arguments.pageCollectionId), arguments.postIdList);
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function removePageFromPageCollection(
		required string csrfToken="",
		required string pageCollectionId,
		required string postId
	) returnformat="json" output="false" hint="Takes one Page out of a Page Collection, from the Remove button on the Page Collection Detail window. dissolved is true when that left the Collection under its minimum and it was deleted; message then says why." {

		var removeResult = "";
		response = {};
		response[ "success" ] = false;
		response[ "dissolved" ] = false;
		response[ "message" ] = "";
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
		}

		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			removeResult = application.blog.pageCollections.removePageFromPageCollection(val(arguments.pageCollectionId), val(arguments.postId));
			response[ "success" ] = removeResult["removed"];
			response[ "dissolved" ] = removeResult["dissolved"];
			response[ "message" ] = removeResult["message"];
			if (not removeResult["removed"]) {
				response[ "errorMessage" ] = "This page collection no longer exists.";
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function savePageCollectionMemberOrder(
		required string csrfToken="",
		required string pageCollectionId,
		required string postIdOrderedList
	) returnformat="json" output="false" hint="Saves a new drag-and-drop member order, from Configure Page Collections." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			response[ "success" ] = application.blog.pageCollections.savePageCollectionMemberOrder(val(arguments.pageCollectionId), arguments.postIdOrderedList);
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function savePageCollectionTheme(
		required string csrfToken="",
		required string pageCollectionId,
		required string themeRef
	) returnformat="json" output="false" hint="Sets the theme used to render a Collection's own listing view, from Configure Page Collections." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			response[ "success" ] = application.blog.themes.savePageCollectionTheme(val(arguments.pageCollectionId), val(arguments.themeRef));
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function saveHomepageSettings(
		required string csrfToken="",
		string homepageShowPages="false",
		string homepagePageIdList="" hint="Comma separated, ordered list of PostIds.",
		string homepageShowCollections="false",
		string homepageCollectionIdList="" hint="Comma separated, ordered list of PageCollectionIds.",
		string homepageShowBlogPosts="false"
	) returnformat="json" output="false" hint="Saves the Configure Homepage picker - three independently toggled, additive sections." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			saveOk = application.blog.pageCollections.saveHomepageSettings(
				showPages=arguments.homepageShowPages,
				pageIdList=arguments.homepagePageIdList,
				showCollections=arguments.homepageShowCollections,
				collectionIdList=arguments.homepageCollectionIdList,
				showBlogPosts=arguments.homepageShowBlogPosts);
			if (saveOk) {
				response[ "success" ] = true;
			} else {
				response[ "errorMessage" ] = "Choose at least one page/collection for any section you turned on, and make sure every collection already has at least 2 pages.";
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function saveMenuSettings(
		required string csrfToken="",
		string linksJson="[]" hint="JSON array of {label, linkUrl, newWindow}, in display order.",
		string collectionsMenuLabel="",
		string mobileMenuLabel="",
		string combineMenus="" hint="true: Categories and the collections menu are one menu on computers too (2026-10-24)."
	) returnformat="json" output="false" hint="Saves the Configure Menu window (2026-10-10, 4.8): the owner's Menu links and the two top menu labels. See blog.cfc's saveMenuSettings." {

		response = {};
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		// Same capability as Configure Theme, since the menu is part of the site's look.
		secureFunction('EditTheme');

		if (application.Udf.isLoggedIn()) {
			try {
				menuLinks = deserializeJson(arguments.linksJson);
				if (not isArray(menuLinks)) {
					menuLinks = [];
				}
				// Saved first: saveMenuSettings clears the cached menus.
				if (structKeyExists(application, "events")) {
					application.events.setSetting(0, "menuCombined", isBoolean(arguments.combineMenus) and arguments.combineMenus ? "1" : "0");
				}
				saveResult = application.blog.pageCollections.saveMenuSettings(links=menuLinks, collectionsMenuLabel=arguments.collectionsMenuLabel, mobileMenuLabel=arguments.mobileMenuLabel);
				response[ "success" ] = saveResult.success;
				response[ "errorMessage" ] = saveResult.errorMessage;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The menu could not be saved: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') {
			return response;
		} else {
			return serializeJSON(response);
		}
	}

	remote function getUpNextSignature(
		required string csrfToken="",
		string fresh="false" hint="true: work it out again now (an admin window was just closed)."
	) returnformat="json" output="false" hint="The admin home's Up next row (5.0, 2026-10-28): the fingerprint of the cards this person would see now (AdminHome.cfc upNextSignature), so the page can redraw them when it changes." {
		var response = { "success": false, "signature": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (application.Udf.isLoggedIn()) {
			try {
				response[ "signature" ] = application.blog.getAdminHome().upNextSignature(fresh = isBoolean(arguments.fresh) and arguments.fresh);
				response[ "success" ] = true;
			} catch (any cfcatch) { response[ "message" ] = cfcatch.message; }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function hideUpNext(
		required string csrfToken="",
		string kind="",
		string signature=""
	) returnformat="json" output="false" hint="The admin home's Up next row (5.0): hides one suggestion (its x) until something new happens (AdminHome.cfc hide)." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (application.Udf.isLoggedIn() and len(arguments.kind)) {
			application.blog.getAdminHome().hide(arguments.kind, arguments.signature);
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getPostRevision(
		required string csrfToken="",
		string postId="",
		string revisionId=""
	) returnformat="json" output="false" hint="The Revision history window's View and Restore (2026-11-18, PostRevisions.cfc): one revision of a post, its text ready for the editor. Returns { success, kind, when, title, description, alias, body, header, css, javaScript, categories, tags, released }." {
		var response = { "success": false };
		var rev = {};
		var body = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and val(arguments.postId) and val(arguments.revisionId)) {
			rev = application.blog.getPostRevisions().get(val(arguments.postId), val(arguments.revisionId));
			if (not structIsEmpty(rev)) {
				// The same as Edit Post does with a post's text when it opens (postDetail.cfm).
				body = rev.columns.Body ?: "";
				if (len(rev.columns.MoreBody ?: "")) { body = body & '<more/> ' & rev.columns.MoreBody; }
				body = RendererObj.renderCodeForPrism(RendererObj.renderScriptsToTinyMce(body));
				response = {
					"success": true, "kind": rev.kind,
					"when": dateFormat(rev.date, "mmm d, yyyy") & " " & timeFormat(rev.date, "h:mm tt"),
					"title": rev.columns.Title ?: "", "description": rev.columns.Description ?: "", "alias": rev.columns.PostAlias ?: "",
					"body": body, "header": rev.columns.PostHeader ?: "", "css": rev.columns.CSS ?: "", "javaScript": rev.columns.JavaScript ?: "",
					"categories": rev.categories, "tags": rev.tags, "released": rev.columns.Released ?: "" };
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function bringBackPost(
		required string csrfToken="",
		string postId="" hint="The deleted post's old id."
	) returnformat="json" output="false" hint="Deleted posts and pages (window 131, 2026-11-18): brings a deleted post back from the copy kept when it was deleted (PostRevisions.cfc bringBack). Returns { success, postId, message }." {
		var response = { "success": false, "postId": 0, "message": "" };
		var r = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and val(arguments.postId)) {
			setting requesttimeout="300";
			try {
				r = application.blog.getPostRevisions().bringBack(val(arguments.postId), val(application.blog.users.getUserIdByUserName(session.userName)));
				response = { "success": r.success, "postId": r.postId, "message": r.message };
			} catch (any cfcatch) {
				response[ "message" ] = "It couldn't be brought back: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function exportPostPackage(
		required any csrfToken="",
		string postId=""
	) returnformat="plain" output="false" hint="Edit Post's Download (2026-11-18): one post or page as a Galaxie Blog package (a zip): its text, comments, categories, tags and pictures. Import and Export brings it in on any Galaxie blog." {
		var made = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			cfheader(statuscode="403");
			return "Invalid token";
		}
		secureFunction('EditPost,ReleasePost');
		if (not application.Udf.isLoggedIn() or not val(arguments.postId)) {
			cfheader(statuscode="403");
			return "Not signed in";
		}
		setting requesttimeout="300";
		made = createObject("component", application.modelsComponentPath & ".BlogPackage").init().exportPackage(val(arguments.postId));
		cfheader(name="Content-Disposition", value='attachment; filename="#made.fileName#"');
		cfcontent(type="application/zip", file=made.path, deletefile="true");
	}

	remote function autosavePost(
		required string csrfToken="",
		string postId="",
		string title="",
		string description="",
		string body="" hint="Packed in the browser (bypassScriptProtection).",
		string clientStamp="0"
	) returnformat="json" output="false" hint="Edit Post's autosave (2026-11-18, owner): keeps a crash copy of the title, description and editor content. Never a revision and never the live post (PostAutosave.cfc). Returns { success }." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and val(arguments.postId)) {
			application.blog.getPostAutosave().save(
				postId = val(arguments.postId),
				userId = val(application.blog.users.getUserIdByUserName(session.userName)),
				title = application.Udf.unpackFromBrowser(arguments.title),
				description = application.Udf.unpackFromBrowser(arguments.description),
				body = application.Udf.unpackFromBrowser(arguments.body),
				clientStamp = isNumeric(arguments.clientStamp) ? arguments.clientStamp : 0);
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function discardPostAutosave(
		required string csrfToken="",
		string postId=""
	) returnformat="json" output="false" hint="Edit Post's Discard (2026-11-18): deletes this person's autosave of a post. Returns { success }." {
		var response = { "success": false };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and val(arguments.postId)) {
			application.blog.getPostAutosave().discard(val(arguments.postId), val(application.blog.users.getUserIdByUserName(session.userName)));
			response[ "success" ] = true;
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	// Scenes (2026-10-19, Galaxie 5): the Scenes window (106) and the Scene editor (107). The work is done by
	// application.blog.getScenes() (models/Scenes.cfc).
	remote function saveScene(
		required string csrfToken="",
		sceneId="0" hint="0 for a new scene.",
		string alias="" hint="What posts use to show the scene. Only used for a new scene; an existing scene keeps its alias.",
		active="true",
		string sceneJson="{}" hint="The scene in the engine's own shape: { name, pageColour, settings, sections: [...] }."
	) returnformat="json" output="false" hint="Saves a scene from the Scene editor (window 107), then clears the cached pages of the posts that show it." {

		var response = { "success": false, "errorMessage": "", "sceneId": 0 };
		var scenes = "";
		var existing = {};
		var sceneAlias = trim(arguments.alias);

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			try {
				scenes = application.blog.getScenes();
				if (val(arguments.sceneId) gt 0) {
					existing = scenes.getScene(val(arguments.sceneId));
					if (structIsEmpty(existing)) {
						throw(type="GalaxieBlog.Scenes", message="This scene no longer exists.");
					}
					sceneAlias = existing.alias;
				} else if (not reFind("^[A-Za-z0-9_-]{1,80}$", sceneAlias)) {
					throw(type="GalaxieBlog.Scenes", message="The name used in posts can only have letters, numbers, dashes and underscores.");
				} else if (scenes.aliasExists(sceneAlias)) {
					throw(type="GalaxieBlog.Scenes", message="Another scene already uses the name '#sceneAlias#' in posts. Pick another one.");
				}
				response[ "sceneId" ] = scenes.saveScene(sceneAlias, arguments.sceneJson, isBoolean(arguments.active) and arguments.active);
				flushWebFormPosts(scenes.getPostIdsUsing(sceneAlias));
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The scene could not be saved: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function uploadSceneImage(
		required string csrfToken="",
		// The uploaded file's form field. Declared so strict argument checking accepts it; cffile reads it from the form.
		file=""
	) returnformat="json" output="false" hint="A picture uploaded from the Scene editor (window 107). Returns location and phoneLocation (with {baseUrl} in front, as scenes store them)." {

		var response = { "success": false, "errorMessage": "", "location": "", "phoneLocation": "" };
		var saved = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			try {
				saved = application.blog.getScenes().saveUploadedImage("file");
				response[ "location" ] = saved.location;
				response[ "phoneLocation" ] = saved.phoneLocation;
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The picture could not be saved: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getHeroTextPreview(
		required string csrfToken="",
		required any postId="0"
	) returnformat="json" output="false" hint="The post's hero text drawn as the post page draws it (Renderer.cfc getHeroTextHtml), for the preview layer over the Hero editor's picture (2026-10-23, owner: the text didn't show there). Returns { success, html }; html is empty when the post has no hero text." {
		var response = { "success": false, "html": "" };
		var heroPost = [];
		var row = {};
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			heroPost = application.blog.posts.getPostByPostId(val(arguments.postId), true, true);
			if (arrayLen(heroPost)) {
				row = heroPost[1];
				response[ "html" ] = createObject("component", application.rendererComponentPath).getHeroTextHtml(text = row["HeroOverlayText"] ?: "",
					subText = row["HeroOverlaySubText"] ?: "", color = row["HeroOverlayTextColor"] ?: "", font = row["HeroOverlayFont"] ?: "",
					size = row["HeroOverlayFontSize"] ?: "", sizePhone = row["HeroOverlayFontSizePhone"] ?: "", shadow = row["HeroOverlayShadow"] ?: "",
					shadowColor = row["HeroOverlayShadowColor"] ?: "", glowColor = row["HeroOverlayGlowColor"] ?: "",
					glowOpacity = row["HeroOverlayGlowOpacity"] ?: "", glowSoftness = row["HeroOverlayGlowSoftness"] ?: "");
				response[ "success" ] = true;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getCoverImageReminder(
		required string csrfToken="",
		required any postId="0"
	) returnformat="json" output="false" hint="Whether to remind the owner to add a Hero Cover Image after a save (5.03, owner 11-02): the post's hero is a kind that Google and the social sites can't use as its picture (a scene, a video, a map, a carousel, a gradient or an animation), and there is no cover image or share picture set. kind names the hero, eg. 'a scene'." {
		var response = { "success": false, "needed": false, "kind": "", "unusedCover": false };
		var hero = {};
		var post = {};
		var rows = [];
		var value = function (key) { return structKeyExists(post, key) and not isNull(post[key]) ? trim(toString(post[key])) : ""; };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId) and val(arguments.postId) gt 0) {
			try {
				rows = application.blog.posts.getPostByPostId(val(arguments.postId), true, true);
				if (arrayLen(rows)) {
					post = rows[1];
					/* From Hero.cfc (2026-11-06, the hero pipeline). Nothing to share but the theme's logo: remind. The hero is a picture and
					the post still has a cover, which nothing uses then (11-05, owner): the page offers to remove it (removeHeroCoverImage). */
					hero = application.blog.getHeroes().getHero(post);
					if (hero.sharePictureSource eq "none" and hero.kind neq "none") {
						response[ "kind" ] = hero.kind eq "movingHero" ? "a moving hero" : (hero.kind eq "scene" ? "a scene" : application.blog.getHeroes().describe(hero.kind));
						response[ "needed" ] = true;
					} else if (len(hero.coverUrl) and hero.sharePictureSource eq "heroPicture") {
						response[ "unusedCover" ] = true;
					}
				}
				response[ "success" ] = true;
			} catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getHeroSummary(
		required string csrfToken="",
		required any postId="0"
	) returnformat="json" output="false" hint="The line under the post editor's Hero button (2026-10-20): the post's scene and hero text, eg. 'Scene: Delicate Arch'. Empty when it has neither." {
		var response = { "success": false, "summary": "" };
		var sceneAlias = "";
		var sceneList = "";
		var sceneName = "";
		var heroPost = [];
		var heroText = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			try {
				sceneAlias = application.blog.getScenes().getPostScene(val(arguments.postId));
				if (len(sceneAlias)) {
					sceneList = application.blog.getScenes().listScenes();
					cfloop(query="sceneList") { if (sceneList.Alias eq sceneAlias) { sceneName = sceneList.Name; } }
				}
				heroPost = application.blog.posts.getPostByPostId(val(arguments.postId), true, true);
				if (arrayLen(heroPost) and structKeyExists(heroPost[1], "HeroOverlayText") and not isNull(heroPost[1]["HeroOverlayText"])) {
					heroText = trim(reReplace(toString(heroPost[1]["HeroOverlayText"]), "<[^>]*>", "", "all"));
				}
				if (len(sceneAlias)) {
					response[ "summary" ] = "Scene: " & (len(sceneName) ? sceneName : sceneAlias);
				} else if (len(heroText)) {
					response[ "summary" ] = "Hero text: " & left(heroText, 60) & (len(heroText) gt 60 ? "..." : "");
				}
				response[ "success" ] = true;
			} catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function setPostScene(
		required string csrfToken="",
		required any postId="0",
		string alias=""
	) returnformat="json" output="false" hint="Shows a scene at the top of a post, or none (an empty alias), from the post's Scene window (108). Changes only the scene line of the post's header, then clears the post's cached page." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			try {
				application.blog.getScenes().setPostScene(val(arguments.postId), arguments.alias);
				flushWebFormPosts([val(arguments.postId)]);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The scene could not be set: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function savePostHeroParallax(
		required string csrfToken="",
		required any postId="0",
		string starter="",
		string heading="",
		string line="",
		string align="center",
		string textPosition="",
		string remove="false",
		string ending="",
		// The heading's look (11-04, the Moving hero wizard): see Scenes.cfc usePostHeroParallax.
		string color="",
		string font="",
		string fontSize="",
		string fontSizePhone="",
		string shadow="",
		string shadowColor="",
		string glowColor="",
		string glowOpacity="",
		string glowSoftness="",
		string textMotion=""
	) returnformat="json" output="false" hint="The Hero editor's Parallax hero panel (2026-10-25): makes or changes the post's own parallax hero (Scenes.cfc usePostHeroParallax) - starter is a ready-made picture's key, or 'photo' for the post's own picture - or, with remove=true, takes it off the post. Clears the post's cached page." {
		var response = { "success": false, "errorMessage": "", "sceneId": 0, "clearedVideo": false };
		var heroPost = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			try {
				if (isBoolean(arguments.remove) and arguments.remove) {
					application.blog.getScenes().setPostScene(val(arguments.postId), "");
				} else {
					application.blog.getScenes().usePostHeroParallax(postId = val(arguments.postId), starter = arguments.starter, heading = arguments.heading,
						line = arguments.line, align = arguments.align, textPosition = arguments.textPosition, ending = arguments.ending,
						color = arguments.color, font = arguments.font, fontSize = arguments.fontSize, fontSizePhone = arguments.fontSizePhone, shadow = arguments.shadow, shadowColor = arguments.shadowColor,
						glowColor = arguments.glowColor, glowOpacity = arguments.glowOpacity, glowSoftness = arguments.glowSoftness, textMotion = arguments.textMotion);
					response[ "sceneId" ] = application.blog.getScenes().getSceneIdByAlias("post-hero-" & val(arguments.postId));
					/* Last hero wins (blog.cfc applyLastHeroWins): a moving hero takes the place of every other hero, and the hero text comes
					off (the moving hero has its own heading; the window starts from the old text). clearedVideo (kept for the Moving hero
					window) is true when anything came off, so the Hero window's preview is redrawn. */
					transaction {
						heroPost = entityLoad("Post", { postId = val(arguments.postId) }, true);
						if (not isNull(heroPost) and application.blog.posts.applyLastHeroWins(heroPost, "movingHero")) {
							entitySave(heroPost);
							response[ "clearedVideo" ] = true;
						}
					}
					application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
				}
				flushWebFormPosts([val(arguments.postId)]);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The moving hero could not be saved: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getHeroPictures(
		required string csrfToken="",
		required any postId="0"
	) returnformat="json" output="false" hint="For Edit picture (11-05): heroPicture is the hero's picture when the hero is a picture (no scene, map or carousel), coverPicture the Hero Cover Image; either is empty when there is none." {
		var response = { "success": false, "heroPicture": "", "coverPicture": "" };
		var hero = {};
		var rows = [];
		var post = {};
		var value = function (key) { return structKeyExists(post, key) and not isNull(post[key]) ? trim(toString(post[key])) : ""; };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId) and val(arguments.postId) gt 0) {
			try {
				rows = application.blog.posts.getPostByPostId(val(arguments.postId), true, true);
				if (arrayLen(rows)) {
					post = rows[1];
					// The hero's picture only when the hero is a picture (Hero.cfc, 2026-11-06).
					hero = application.blog.getHeroes().getHero(post);
					if (hero.kind eq "picture") { response[ "heroPicture" ] = hero.heroPictureUrl; }
					response[ "coverPicture" ] = value("HeroCoverImageUrl");
				}
				response[ "success" ] = true;
			} catch (any cfcatch) {}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function removeHeroCoverImage(
		required string csrfToken="",
		required any postId="0"
	) returnformat="json" output="false" hint="Takes the Hero Cover Image off a post (11-05, owner: deleting the picture in the Cover window did nothing). The picture's files stay; cards and sharing go back to the hero picture, a video's cover, or the theme's logo." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId) and val(arguments.postId) gt 0) {
			try {
				application.blog.posts.savePostHeroCoverImage(postId = val(arguments.postId), heroCoverImageUrl = "");
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The cover could not be removed: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function removePostHero(
		required string csrfToken="",
		required any postId="0"
	) returnformat="json" output="false" hint="The Hero window's Remove hero button (11-04): takes whatever hero the post has off it - picture, video, carousel, map, gradient, animation or its moving hero. A full-page scene, the cover and the hero text stay. Nothing is deleted from the media library." {
		var response = { "success": false, "errorMessage": "" };
		var post = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isValid("integer", arguments.postId)) {
			try {
				transaction {
					post = entityLoad("Post", { postId = val(arguments.postId) }, true);
					if (isNull(post)) { throw(type="GalaxieBlog.Hero", message="This post no longer exists."); }
					// The same fields savePostHeroGradient clears to make a gradient the only hero (blog.cfc).
					post.setEnclosureMedia(javaCast("null",""));
					post.setEnclosureMap(javaCast("null",""));
					post.setEnclosureCarousel(javaCast("null",""));
					post.setHeroGradient("");
					post.setHeroAnimationEffect("");
					post.setHeroAnimationOptions("");
					entitySave(post);
				}
				// The post's own moving hero only; a full-page scene is taken off in the Scene editor.
				if (application.blog.getScenes().getPostScene(val(arguments.postId)) eq "post-hero-" & val(arguments.postId)) {
					application.blog.getScenes().setPostScene(val(arguments.postId), "");
				}
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Hero" ? cfcatch.message : "The hero could not be removed: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function savePostHeroText(
		required string csrfToken="",
		required any postId="0",
		string heading="",
		string subText="",
		string colour="",
		string font="",
		string size="",
		string sizePhone="",
		string shadow="",
		string shadowColour="",
		string glowColour="" hint="Empty for no glow.",
		string glowOpacity="" hint="10 to 100 (percent).",
		string glowSoftness="" hint="4 to 60 (px)."
	) returnformat="json" output="false" hint="The text over a post's image, gradient or animated hero, from the Hero text window (109, 2026-10-19, Galaxie 5). Anything out of range is dropped rather than refused: an unknown color or shadow becomes empty (the default), a size is kept between 12 and 120 px." {
		// No heroStyle (2026-10-24): the style is chosen in the Hero editor (savePostHeroStyle below), so saving the text leaves it alone.

		var response = { "success": false, "errorMessage": "" };
		var heroText = {};
		var colourPattern = "^##[0-9A-Fa-f]{3,8}$";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			heroText = {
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
			};
			try {
				application.blog.posts.savePostHeroText(val(arguments.postId), heroText);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.HeroText" ? cfcatch.message : "The hero text could not be saved: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function savePostHeroStyle(
		required string csrfToken="",
		required string postId="",
		string heroStyle=""
	) returnformat="json" output="false" hint="A post's hero style from the style cards in the Hero editor (2026-10-24; it was in the Hero text window, but it is the whole hero's style): classic, held, band or magazine, or empty for the blog's choice. Saved on click." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			try {
				application.blog.posts.savePostHeroStyle(val(arguments.postId), listFind("classic,held,band,magazine,parallax", arguments.heroStyle) ? arguments.heroStyle : "");
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.HeroText" ? cfcatch.message : "The hero style could not be saved: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function savePostHeroTextMotion(
		required string csrfToken="",
		required string postId="",
		string textMotion=""
	) returnformat="json" output="false" hint="How a post's hero heading moves in a scene style (5.03, 11-06, owner), from the Hero style window: slideIn, words, letters or still, or empty for the default (rises and fades as the page scrolls). Saved on change." {
		var response = { "success": false, "errorMessage": "" };
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');
		if (application.Udf.isLoggedIn() and isNumeric(arguments.postId)) {
			try {
				application.blog.posts.savePostHeroTextMotion(val(arguments.postId), listFind("slideIn,slideInStay,slideInOut,words,letters,still", arguments.textMotion) ? arguments.textMotion : "");
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.HeroText" ? cfcatch.message : "How the heading moves could not be saved: " & cfcatch.message;
			}
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveSceneSettings(
		required string csrfToken="",
		string librarySource="cdn"
	) returnformat="json" output="false" hint="Blog-wide scene settings from the Scenes window (106): where the animation library is loaded from ('cdn' or 'local'). Clears the cached pages of the posts that show scenes, as they carry this choice." {

		var response = { "success": false, "errorMessage": "" };
		var scenes = "";
		var list = "";
		var postIds = [];

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			try {
				scenes = application.blog.getScenes();
				scenes.setSetting("librarySource", arguments.librarySource eq "local" ? "local" : "cdn");
				list = scenes.listScenes();
				cfloop(query="list") {
					arrayAppend(postIds, scenes.getPostIdsUsing(list.Alias), true);
				}
				flushWebFormPosts(postIds);
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The setting could not be saved: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveSceneTemplate(
		required string csrfToken="",
		string name="",
		string description="",
		string sceneJson="{}",
		templateId="0" hint="11-07: an existing one to change; 0 adds a new one."
	) returnformat="json" output="false" hint="Keeps the scene open in the Scene editor (107) as one of the owner's own ready-made scenes, for the New scene gallery." {

		var response = { "success": false, "errorMessage": "", "templateId": 0 };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			try {
				response[ "templateId" ] = application.blog.getScenes().saveTemplate(arguments.name, arguments.description, arguments.sceneJson, val(arguments.templateId));
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = cfcatch.type eq "GalaxieBlog.Scenes" ? cfcatch.message : "The ready-made scene could not be saved: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteSceneTemplate(
		required string csrfToken="",
		required any templateId="0"
	) returnformat="json" output="false" hint="Removes one of the owner's own ready-made scenes from the New scene gallery." {

		var response = { "success": false, "errorMessage": "" };

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.templateId)) {
			try {
				application.blog.getScenes().deleteTemplate(val(arguments.templateId));
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The ready-made scene could not be removed: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function deleteScene(
		required string csrfToken="",
		required any sceneId="0"
	) returnformat="json" output="false" hint="Deletes a scene (Scenes window 106). Posts that showed it show nothing in its place." {

		var response = { "success": false, "errorMessage": "" };
		var scene = {};

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn() and isNumeric(arguments.sceneId)) {
			try {
				scene = application.blog.getScenes().getScene(val(arguments.sceneId));
				if (not structIsEmpty(scene)) {
					application.blog.getScenes().deleteScene(val(arguments.sceneId));
					flushWebFormPosts(application.blog.getScenes().getPostIdsUsing(scene.alias));
				}
				response[ "success" ] = true;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "The scene could not be deleted: " & cfcatch.message;
			}
		}

		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function getAndDismissPendingDissolveNotices(
		required string csrfToken=""
	) returnformat="json" output="false" hint="Called once when the admin UI loads. Returns and dismisses any queued Page Collection dissolve notices." {

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			info = application.blog.pageCollections.getAndDismissPendingDissolveNotices();
		} else {
			info = {hasNotice=false, message=""};
		}

		if (application.serverProduct eq 'Lucee') {
			return info;
		} else {
			return serializeJSON(info);
		}
	}

	remote function getPageCollectionsForGrid(
		required string csrfToken="",
		gridType="kendo" hint="Either kendo or jsGrid",
		// Not used for filtering (this grid filters client-side only) - declared purely so jsGrid's own field-based filter query params don't trip CF's strict argument matching (same issue/fix as getPostsForGrid's blogSortDate argument).
		title="",
		description="",
		status="",
		created=""
	) returnformat="json" output="false" hint="Returns a json array/object to populate the Configure Page Collections grid (Kendo or jsGrid) - same shape convention as getPostsForGrid/getCategoriesForGrid." {

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost,ReleasePost');

		Data = application.blog.pageCollections.getPageCollectionsForGrid();

		local.invokeArgs = {};
		local.invokeArgs["hqlQueryObj"] = Data;
		local.invokeArgs["includeTotal"] = "false";
		local.invokeArgs["overRideTotal"] = "false";
		local.invokeArgs["newTotal"] = "";
		if (arguments.gridType eq 'jsGrid') {
			local.invokeArgs["includeDataHandle"] = "true";
			local.invokeArgs["dataHandleName"] = "data";
		} else {
			local.invokeArgs["includeDataHandle"] = "false";
			local.invokeArgs["dataHandleName"] = "";
		}
		if (application.serverProduct eq 'Lucee') {
			local.invokeArgs["serializeData"] = "false";
		}
		jsonString = jsonArray.convertHqlQuery2JsonStruct(argumentCollection = local.invokeArgs);

		return jsonString;
	}

	remote function getScheduledReleaseInfo(
		required string csrfToken="",
		required string postId
	) returnformat="json" output="false" hint="Returns whether a post has a pending scheduled release, for the Schedule Release window." {

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			info = application.blog.posts.getScheduledReleaseInfo(arguments.postId);
		} else {
			info = {scheduled=false, startDate="", startTime=""};
		}

		if (application.serverProduct eq 'Lucee') {
			return info;
		} else {
			return serializeJSON(info);
		}
	}

	remote function scheduleRelease(
		required string csrfToken="",
		required string postId,
		required string releaseDate,
		required string releaseTime
	) returnformat="json" output="false" hint="Sets a post's Date Posted to a future date/time and schedules it to release itself then, from the Schedule Release window." {

		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			try {
				releaseDateTime = createDateTime(
					year(arguments.releaseDate), month(arguments.releaseDate), day(arguments.releaseDate),
					listFirst(arguments.releaseTime, ":"), listGetAt(arguments.releaseTime, 2, ":"), 0);
				scheduleResult = application.blog.posts.scheduleRelease(postId=arguments.postId, releaseDateTime=releaseDateTime);
				response[ "success" ] = scheduleResult.success;
				response[ "errorMessage" ] = scheduleResult.errorMessage;
			} catch (any cfcatch) {
				response[ "errorMessage" ] = "<ul><li>" & cfcatch.message & "</li></ul>";
			}
		} else {
			response[ "errorMessage" ] = "<ul><li>Not logged on</li></ul>";
		}

		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
		return thisResponse;
	}

	remote function cancelScheduledRelease(
		required string csrfToken="",
		required string postId
	) returnformat="json" output="false" hint="Cancels a post's pending scheduled release, from the Schedule Release window." {

		response[ "success" ] = false;
		response[ "errorMessage" ] = "";

		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AddPost,EditPost,ReleasePost');

		if (application.Udf.isLoggedIn()) {
			response[ "success" ] = application.blog.posts.cancelScheduledRelease(arguments.postId);
		} else {
			response[ "errorMessage" ] = "<ul><li>Not logged on</li></ul>";
		}

		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}
		return thisResponse;
	}
						
	// ********************************************************************************************************************
		// The shop's admin windows (2026-10-21): Products (111), a product (112), Orders (113) and an order (114). The work is
		// done by application.shop (models/Shop.cfc), which checks everything again. Same capability as Forms and Bookings,
		// since orders hold buyers' names, emails and addresses.
	// *********************************************************************************************************************

	remote function getAdminNote(
		required string csrfToken="",
		string kind="",
		itemId="0"
	) returnformat="json" output="false" hint="The private note on a post, product, order and the like, for a window that switches records (the Themes window)." {
		var response = { "note": "", "updatedBy": "", "updated": "" };
		var found = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (application.Udf.isLoggedIn() and application.blog.getAdminNotes().isKind(arguments.kind)) {
			found = application.blog.getAdminNotes().getNote(arguments.kind, val(arguments.itemId));
			response = { "note": found.note, "updatedBy": found.updatedBy, "updated": found.updated };
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

	remote function saveAdminNote(
		required string csrfToken="",
		string kind="",
		itemId="0",
		string note=""
	) returnformat="json" output="false" hint="Saves the private note on a post, product, order and the like (admin/adminInterface/adminNotes.cfm, 2026-10-22)." {
		var response = { "success": false, "errorMessage": "", "updatedBy": "", "updated": "" };
		var saved = "";
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
		}
		if (application.Udf.isLoggedIn() and application.blog.getAdminNotes().isKind(arguments.kind) and val(arguments.itemId) gt 0) {
			try {
				saved = application.blog.getAdminNotes().saveNote(arguments.kind, val(arguments.itemId), arguments.note, session.userName ?: "");
				response[ "success" ] = true;
				response[ "updatedBy" ] = saved.updatedBy;
				response[ "updated" ] = saved.updated;
			} catch (any cfcatch) { response[ "errorMessage" ] = "The note could not be saved: " & cfcatch.message; }
		}
		if (application.serverProduct eq 'Lucee') { return response; } else { return serializeJSON(response); }
	}

}
	
