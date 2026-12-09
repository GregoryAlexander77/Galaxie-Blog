<!--- Admin tool: only for a logged-in user who can change server settings (2026-10-14). --->
<cfscript>
	if (not (application.Udf.isLoggedIn() and structKeyExists(session, "capabilityList") and listFindNoCase(session.capabilityList, "EditServerSetting"))) {
		cfheader(statuscode="404");
		cfcontent(reset="true");
		abort;
	}
	temporarillyBypassSecurity = false;
</cfscript>
<!--- Don't allow anyone who is not authorized to consume this page as it may overwrite current data. --->
<cfif temporarillyBypassSecurity or (application.Udf.isLoggedIn() and find('EditServerSetting', session.capabilityList))>

	<!---<cfsilent>--->
	<!--- This is consumed from the Application.cfm template after ORM creates the initial database. --->

	<!--- Setting this to true will delete data from the tables and reseed the index. Only use in development. This only works with SQL Server. I may use ORM's truncate statement if this causes any issues. --->
	<cfscript>
		resetTables = false;
		tablesToPopulate = 'all';
		// all
		dsn = '';
	</cfscript>
	<cfif dsn eq ''>
		<p>Please type in the DSN at the top of this template.</p>
		<cfabort>
	</cfif>
	<cfscript>
		debug = false;
		// What is the directory of the blogCfc data files?
		dir = expandPath( "../../" ) & "common\data\files\blogCfcImport\";
	</cfscript>
	

	<!--- See if the files exist. --->
	<cfif not fileExists(dir & "getBlogCfcCategories.txt")>
		<p>Please run the generateBlogCfcDataFiles.cfm template to generate the necessary WDDX files and upload them to the <cfoutput>#application.baseUrl#</cfoutput>/tools/data/files/blogCfcImport directory.</p>
	<cfelse>

		<!---<cffile action="read" file="#dir##fileName#" variable="QueryObj">--->


		<!--- Let's insert the data. First we need to populate the database. --->

		<!--- ******************************************************************************************
			Categories
		********************************************************************************************--->
		<cfif tablesToPopulate eq 'Category' or tablesToPopulate eq 'all'>	
			<cfscript>
				if (resetTables) {
					// Delete post category lookup first
					reset = queryExecute("DELETE FROM PostCategoryLookup;
					DBCC CHECKIDENT ('[PostCategoryLookup]', RESEED, 0);", {}, { datasource = dsn });
					// Now delete the categories
					reset = queryExecute("DELETE FROM Category;
					DBCC CHECKIDENT ('[Category]', RESEED, 0);", {}, { datasource = dsn });
				}
				// Get the data stored in the ini file.
				fileName = "getBlogCfcCategories.txt";
				cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			</cfscript>

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "getBlogCfcCategories">

			<!--- Loop through the data --->
			<cfoutput query="getBlogCfcCategories">
				<!--- Save the category. This function will not insert duplicate categories. --->
				<cfscript>
					cfinvoke(component=application.blog.categories, method="saveCategory", returnvariable="categoryId") {
						cfinvokeargument(name="categoryUuid", value=categoryid);
						cfinvokeargument(name="category", value=categoryname);
					}
				</cfscript>
			</cfoutput>

			<cfif debug><cfdump var="#getBlogCfcCategories#"></cfif>

		</cfif>	

		<!---****************************************************************************************
		Posts
		*****************************************************************************************--->

		<cfif tablesToPopulate eq 'Post' or tablesToPopulate eq 'all'>	
			<cfscript>
				if (resetTables) {
					// Delete comments first
					reset = queryExecute("DELETE FROM Comment;
					DBCC CHECKIDENT ('[Comment]', RESEED, 0);", {}, { datasource = dsn });
					// Delete related posts
					reset = queryExecute("DELETE FROM RelatedPost;
					DBCC CHECKIDENT ('[RelatedPost]', RESEED, 0);", {}, { datasource = dsn });
					// Delete Post Media
					reset = queryExecute("DELETE FROM PostMedia;
					DBCC CHECKIDENT ('[PostMedia]', RESEED, 0);", {}, { datasource = dsn });
					// Now delete the post
					reset = queryExecute("DELETE FROM Post;
					DBCC CHECKIDENT ('[Post]', RESEED, 0);", {}, { datasource = dsn });
					// Delete Media
					reset = queryExecute("DELETE FROM Media;
					DBCC CHECKIDENT ('[Media]', RESEED, 0);", {}, { datasource = dsn });
				}
				// Get the data stored in the ini file.
				fileName = "getBlogCfcPosts.txt";
				cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			</cfscript>

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "getBlogCfcPosts">

			<!--- Get the base template path and remove the common\data\, then append the enclosure folder --->
			<cfset newEnclosurePath = getDirectoryFromPath( replaceNoCase( getBaseTemplatePath(), "common\data\", "" ) ) & "assets\enclosures\">

			<!--- Loop through the data --->
			<cfoutput query="getBlogCfcPosts"><!---startRow="1" maxRows="10"--->
				<!--- Debugging
				Processing record #currentRow#<br/>
				id: #id#<br/>
				title: #title#<br/>
				enclosure: #enclosure#<br/>
				--->
				<!--- Invoke the insertNewPost function. This will return the new postId --->
				<cfscript>
					cfinvoke(component=application.blog.posts, method="insertNewPost", returnvariable="postId") {
						cfinvokeargument(name="postUuid", value=id);
						cfinvokeargument(name="author", value="1");
						cfinvokeargument(name="title", value=title);
						cfinvokeargument(name="description", value=left(body, 125));
						cfinvokeargument(name="datePosted", value=dateFormat(posted, 'medium'));
						cfinvokeargument(name="timePosted", value=timeFormat(posted, 'medium' ));
					}
					// new postId: #postId#<br/>
					// Now that the new post was made, update the mediaUrl if there is an enclosure
					// Get the image from the path. We are going to remove the oldEnclosurePath from the enclosure
					imageName = listLast(getBlogCfcPosts.enclosure[currentRow], '\');
					// Get rid of the '/enclosures' if it exists
					imageName = replaceNoCase(imageName, 'enclosures/', '');
					newImageUrl = application.baseUrl & "/assets/enclosures/";
					newImagePath = expandPath(newImageUrl);
					// #enclosure#<br/> #imageName#<br/>#newImageUrl#<br/> #newImagePath#<br/>
					// See if the media already exists. This will return a numeric value of the mediaId. If it does not exist, it will return a 0
					cfinvoke(component=application.blog.media, method="getPostEnclosureMediaIdByUrl", returnvariable="mediaId") {
						cfinvokeargument(name="postId", value=postId);
						cfinvokeargument(name="mediaUrl", value="#newImageUrl##imageName#");
					}
					if (mediaId gt 0) {
						// update the record.
						cfinvoke(component=application.blog.media, method="updateMediaRecord", returnvariable="mediaId") {
							cfinvokeargument(name="mediaId", value=mediaId);
							cfinvokeargument(name="postId", value=postId);
							cfinvokeargument(name="mediaPath", value="#newImagePath##imageName#");
							cfinvokeargument(name="mediaUrl", value="#newImageUrl##imageName#");
							cfinvokeargument(name="mediaType", value="image");
							// The mime type may not be available
							if (len(mimeType)) {
								cfinvokeargument(name="mimeType", value=mimeType);
							}
							cfinvokeargument(name="enclosure", value="true");
						}
					} else {
						// cfif mediaId gt 0
						// Insert the record to the database.
						cfinvoke(component=application.blog.media, method="insertMediaRecord", returnvariable="mediaId") {
							cfinvokeargument(name="postId", value=postId);
							cfinvokeargument(name="mediaPath", value="#newImagePath##imageName#");
							cfinvokeargument(name="mediaUrl", value="#newImageUrl##imageName#");
							cfinvokeargument(name="mediaType", value="image");
							// The mime type may not be available
							if (len(mimeType)) {
								cfinvokeargument(name="mimeType", value=mimeType);
							}
							cfinvokeargument(name="enclosure", value="true");
						}
					}
					// cfif mediaId gt 0
					// ****************************************************************************************
					// Inspect and modify the post content.
					// *****************************************************************************************
					// Include our objects to manipulate strings
					JSoupObj = createObject("component", application.jsoupComponentPath);
					StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
					// Handle the code issues from previous versions. We need to put a script and pre tags around the code tags when importing.
					newBody = body;
					// Grab the keywords that may be present in the post.
					xmlKeywords = application.blog.posts.inspectPostContentForXmlKeywords(newBody);
					// xmlKeywords: #xmlKeywords#<br/>
					// See if the description is set in the body with a keyword
					if (findNoCase("titleMetaTag", xmlKeywords) gt 0) {
						// Overwrite the title variable.
						title = application.blog.posts.getXmlKeywordValue(newBody, 'titleMetaTag');
						// Sanitize the string
						cfinvoke(component=application.jsoupComponentPath, method="jsoupConvertHtmlToText2", returnvariable="title") {
							cfinvokeargument(name="html", value=title);
						}
						// title: #title#<br/>
						// Remove it from the body
						newBody = StringUtilsObj.removeXmlDirective(str=newBody, xmlDirective='titleMetaTag');
					}
					if (findNoCase("descMetaTag", xmlKeywords) gt 0) {
						// Set the desc variable.
						desc = application.blog.posts.getXmlKeywordValue(newBody, 'descMetaTag');
						// Sanitize the string
						desc = JSoupObj.jsoupConvertHtmlToText2(desc);
						// Now that we have gotten the description from the body- delete it. It is no longer used in this version
						newBody = StringUtilsObj.removeXmlDirective(str=newBody, xmlDirective='descMetaTag');
					} else {
						// Grab the first few sentences from the body
						desc = left(body, 125);
					}
					// Remove Galaxie Blogs 1x LD Json string
					if (newBody contains 'application/ld+json') {
						// Include the string utilities cfc.
						StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
						// Remove the ld+json
						newBody = StringUtilsObj.replaceStringInContent(newBody, '<script type="application/ld+json">', '</script>');
						newBody = StringUtilsObj.replaceStringInContent(newBody, '<attachScript type="application/ld+json">', '</attachScript>');
					}
					// Get the scripts and save them as the header and then remove them
					if (newBody contains 'attachScript') {
						// Get the scripts
						getPostHeader = JSoupObj.getTagFromPost(post=newBody, tag='attachScript');
						// *Don't* remove attachScripts from body. I want them to remain here for now.
						newBody = StringUtilsObj.removeXmlDirective(str=newBody, xmlDirective='attachScript');
					}
					// If the postData tag is empty, get rid of them
					postDataContent = JSoupObj.getTagFromPost(post=newBody, tag="postData");
					if (not len(postDataContent)) {
						// Remove the XML and google structured content from the post between the postData tag
						newBody = StringUtilsObj.removeTag(str=newBody, tag='postData');
					}
					// Add pretags and a script tag for proper PrismJs highlighting. We must to this at the end of other xml directive logic as Jsoup will reformat the code!
					if (findNoCase('<code>', newBody) and findNoCase('</code>', newBody)) {
						// Render the pretags around the code blocks
						newBody = RendererObj.renderPreTagsForPrism(newBody);
						// Remove the opening and closing tags between the code blocks
						newBody = RendererObj.renderCodeForPrism(newBody);
					}
					// ****************************************************************************************
					// Update the post with the rest of the post data.
					// *****************************************************************************************
					cfinvoke(component=application.blog.posts, method="savePost", returnvariable="postId") {
						cfinvokeargument(name="postId", value=postId);
						cfinvokeargument(name="postUuid", value=id);
						cfinvokeargument(name="author", value="1");
						cfinvokeargument(name="title", value=title);
						cfinvokeargument(name="description", value=desc);
						// cfinvokeargument name="jsonLd" value="#jsonLd#"
						// cfinvokeargument name="postHeader" value="#getPostHeader#"
						cfinvokeargument(name="post", value=newBody);
						cfinvokeargument(name="datePosted", value=dateFormat(posted, 'medium'));
						cfinvokeargument(name="timePosted", value=timeFormat(posted, 'medium' ));
						cfinvokeargument(name="mediaId", value=mediaId);
						cfinvokeargument(name="numViews", value=views);
						cfinvokeargument(name="released", value=released);
						cfinvokeargument(name="emailSubscriber", value="false");
					}
				</cfscript>

			</cfoutput>

			<cfif debug><cfdump var="#getBlogCfcPosts#"></cfif>

		</cfif>	

		<!---****************************************************************************************
		Related Posts
		*****************************************************************************************--->

		<cfif tablesToPopulate eq 'RelatedPost' or tablesToPopulate eq 'all'>	
			<cfscript>
				if (resetTables) {
					// The related post records were deleted when deleting posts.
				}
				// Get the data stored in the ini file.
				fileName = "getBlogCfcRelatedPosts.txt";
				cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			</cfscript>

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "getBlogCfcRelatedPosts">

			<!--- Loop through the data --->
			<cfoutput query="getBlogCfcRelatedPosts"> <!---maxrows="10"--->
				<!--- Get the post by the postId --->
				<cfscript>
					getPost = application.blog.posts.getPostByPostUuid(entryid);
					// Get the related post
					getRelatedPost = application.blog.posts.getPostByPostUuid(relatedid);
					if (arrayLen(getPost) and arrayLen(getRelatedPost)) {
						// Save the related posts
						// postId: #getPost[1]["PostId"]# relatedPostId: #getRelatedPost[1]["PostId"]#<br/>
						saveRelatedPost = application.blog.posts.saveRelatedPost(postId=getPost[1]["PostId"], relatedPostId=getRelatedPost[1]["PostId"]);
						// saveRelatedPost: #saveRelatedPost#<br/>
					}
				</cfscript>
			</cfoutput>

			<cfif debug><cfdump var="#getBlogCfcRelatedPosts#"></cfif>

		</cfif>	

		<!---****************************************************************************************
		Post Categories
		*****************************************************************************************--->

		<cfif tablesToPopulate eq 'PostCategory' or tablesToPopulate eq 'all'>	
			<cfscript>
				if (resetTables) {
					// The post category lookup table has already been deleted prior to deleting the category records.
				}
				// Get the data stored in the ini file.
				fileName = "getBlogCfcPostCategories.txt";
				cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			</cfscript>

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "getBlogCfcPostCategories">

			<!--- Loop through the data --->
			<cfoutput query="getBlogCfcPostCategories"> <!---maxrows="10"--->
				<!--- Get the post by the postId --->
				<cfscript>
					getPost = application.blog.posts.getPostByPostUuid(entryidfk);
					// Get the category
					getCategory = application.blog.categories.getCategory(categoryUuid=categoryidfk);
					if (arrayLen(getPost) and arrayLen(getCategory)) {
						// We need to get all of the categories in the array
						cfloop(from="1", to=arrayLen(getCategory), index="i") {
							// Assign the category to the post
							assignCategoryToPost = application.blog.categories.assignCategory(postId=getPost[1]["PostId"], categoryId=getCategory[i]["CategoryId"]);
						}
					}
				</cfscript>
			</cfoutput>

			<cfif debug><cfdump var="#getBlogCfcPostCategories#"></cfif>

		</cfif>	

		<!---****************************************************************************************
		Comments
		*****************************************************************************************--->

		<cfif tablesToPopulate eq 'Comment' or tablesToPopulate eq 'all'>	
			<cfscript>
				if (resetTables) {
					// The comment table was deleted in the post logic.
				}
				// Get the data stored in the ini file.
				fileName = "getBlogCfcPostComments.txt";
				cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			</cfscript>

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "getBlogCfcPostComments">

			<!--- Loop through the data --->
			<cfoutput query="getBlogCfcPostComments">
				<!---dateTimeFormat(posted, 'medium'): #dateTimeFormat(posted, 'medium')#<br/>--->
				<!--- Get the postId --->
				<cfscript>
					postId = getPostIdByUuiId(entryidfk);
					// Convert the posted date to a SQL Server date time
					datePosted = dateTimeFormat(posted, 'medium');
					// See if the comment exists. This gets the comment to the millisecond.
					getComment = application.blog.comments.getCommentByDate(datePosted=datePosted);
					if (not arrayLen(getComment)) {
						// Save the comment
						cfinvoke(component=application.blog.comments, method="addComment", returnvariable="addComment") {
							cfinvokeargument(name="postId", value=postId);
							cfinvokeargument(name="name", value=name);
							cfinvokeargument(name="email", value=email);
							cfinvokeargument(name="website", value=website);
							cfinvokeargument(name="comments", value=comment);
							cfinvokeargument(name="subscribe", value="false");
							cfinvokeargument(name="overrideModeration", value="true");
							cfinvokeargument(name="sendEmail", value="false");
							cfinvokeargument(name="datePosted", value=posted);
						}
					}
				</cfscript>
			</cfoutput>

			<cfif debug><cfdump var="#getBlogCfcPostComments#"></cfif>

		</cfif>	

		<!---****************************************************************************************
		Subscribers
		*****************************************************************************************--->

		<cfif tablesToPopulate eq 'Subscriber' or tablesToPopulate eq 'all'>	
			<cfscript>
				if (resetTables) {
					reset = queryExecute("DELETE FROM Subscriber;
					DBCC CHECKIDENT ('[Subscriber]', RESEED, 0);", {}, { datasource = dsn });
				}
				// Get the data stored in the ini file.
				fileName = "getBlogCfcSubscribers.txt";
				cffile(action="read", file="#dir##fileName#", variable="QueryObj");
			</cfscript>

			<!--- Convert the wddx to a ColdFusion query object --->
			<cfwddx action = "wddx2cfml" input = #QueryObj# output = "getBlogCfcSubscribers">

			<!--- Loop through the data --->
			<cfoutput query="getBlogCfcSubscribers">
				<!--- Add the subscribers. --->
			<cfset addSubscriber = application.blog.comments.addSubscriber(email=#email#)>
			</cfoutput>

			<cfif debug><cfdump var="#Data#"></cfif>

		</cfif>	

		<p>Data import complete.</p>

	</cfif>
				
</cfif>
	
<!---****************************************************************************************
Helper functions
*****************************************************************************************--->	
	
<!--- Post functions --->
<cfscript>
	string function getPostIdByUuiId(required string postUuid hint="Pass in the BlogCfc tblblogentries id. This is the Post.PostUuid") output="false" hint="Gets the post title by the post.id" {
		Data = queryExecute("SELECT
			PostId,
			Title
		FROM Post
		WHERE PostUuid = :postUuid", { postUuid = { value = arguments.postUuid, cfsqltype = "varchar" } }, { datasource = dsn });
		return Data.PostId;
	}

	// Category functions
	string function getBlogCfcCategoryById(required string blogCfcCategoryId hint="Pass in the BlogCfc tblblogentries id.") output="false" hint="Gets the category name by the category.id" {
		Data = queryExecute("SELECT 
			CategoryId,
			CategoryName,
			CategoryAlias
		FROM Category
		WHERE CategoryUuid = :blogCfcCategoryId", { blogCfcCategoryId = { value = arguments.blogCfcCategoryId, cfsqltype = "varchar" } }, { datasource = dsn });
		return Data.CategoryName;
	}

</cfscript>
	

