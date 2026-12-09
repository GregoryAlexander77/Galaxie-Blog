<!--- Common destination --->
<cfscript>
	destination = expandPath("#application.baseUrl#/tools/data/files/blogCfcImport");
	// Set the dsn
	sourceDsn = "SaveWoodCreek";
	// What is the original enclosure path?
	oldEnclosurePath = "D:\home\savewoodcreek.org\wwwroot\blog\enclosures";
	process = 'post';
	// Can be all, category, post, postCategory, relatedPost, comment and subscriber
	debug = true;
	// Reseed SQL if something goes wrong.  You need to run this a couple of times
	// DELETE FROM Comment
	// DBCC CHECKIDENT ('[Comment]', RESEED, 0);
	// DELETE FROM PostCategoryLookup
	// DBCC CHECKIDENT ('[PostCategoryLookup]', RESEED, 0);
	// DELETE FROM RelatedPost
	// DBCC CHECKIDENT ('[RelatedPost]', RESEED, 0);
	// DELETE FROM Post
	// DBCC CHECKIDENT ('[Post]', RESEED, 0);
	// DELETE FROM Media
	// DBCC CHECKIDENT ('[Media]', RESEED, 0);
	// DELETE FROM PostMedia
	// DBCC CHECKIDENT ('[PostMedia]', RESEED, 0);
	// Include the string utilities.
	StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
	// Image cfc for thumbnails
	ImageObj = createObject("component", application.imageComponentPath);
</cfscript>
	
<!---****************************************************************************************
Categories
*****************************************************************************************--->
<cfif process eq 'all' or process eq 'category'>
	<cfscript>
		dataName = "getBlogCfcCategories";
		getBlogCfcCategories = queryExecute("SELECT 
			categoryid,
			categoryname,
			categoryalias
		FROM tblblogcategories", {}, { datasource = sourceDsn });
	</cfscript>

	<cfif debug><cfdump var="#getBlogCfcCategories#"></cfif>

	<cfoutput query="getBlogCfcCategories">
		<!--- Save the category. This function will not insert duplicate categories. --->
		<cfscript>
			cfinvoke(component=application.blog.categories, method="saveCategory", returnvariable="categoryId") {
				cfinvokeargument(name="category", value=categoryname);
			}
		</cfscript>
	</cfoutput>

	<cfwddx
		action="cfml2wddx"
		input="#getBlogCfcCategories#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataName#.txt" output="#blogDataXml#">
</cfif>
	
<!---****************************************************************************************
Posts
*****************************************************************************************--->
<cfif process eq 'all' or process eq 'post'>
	<cfscript>
		dataName = "getBlogCfcPosts";
		getBlogCfcPosts = queryExecute("SELECT 
		   [id]
		  ,[title]
		  ,[body]
		  ,[posted]
		  ,[morebody]
		  ,[alias]
		  ,[username]
		  ,[allowcomments]
		  ,[enclosure]
		  ,[filesize]
		  ,[mimetype]
		  ,[views]
		  ,[released]
		  ,[mailed]
	  FROM tblblogentries", {}, { datasource = sourceDsn });
	</cfscript>

	<cfoutput query="getBlogCfcPosts">

		<!--- Clean up my own artifacts (only applies to GalaxieBlog v1 and not BlogCfc --->
		<cfscript>
			body = replaceNoCase(body, '</postData> ', '', 'all');
			// Invoke the insertNewPost function. This will return the new postId
			cfinvoke(component=application.blog.posts, method="insertNewPost", returnvariable="postId") {
				cfinvokeargument(name="author", value="1");
				cfinvokeargument(name="title", value=title);
				cfinvokeargument(name="description", value=left(body, 125));
				cfinvokeargument(name="datePosted", value=dateFormat( posted, 'yyyy-mm-dd' ));
				cfinvokeargument(name="timePosted", value=timeFormat( posted, 'HH:mm:ss' ));
			}
			// Now that the new post was made, update the mediaUrl if there is an enclosure
			// Get the image from the path. We are going to remove the oldEnclosurePath from the enclosure
			imageName = replaceNoCase(enclosure, oldEnclosurePath, '');
			// Also remove any backslashes and forward slashes
			imageName = replace(imageName, '\', '', 'all');
			imageName = replace(imageName, '/', '', 'all');
			newImageUrl = application.baseUrl & "/assets/enclosures/";
			newImagePath = expandPath(newImageUrl);
		</cfscript>

		<cfif debug>
			newImageUrl: #newImageUrl# imageName = #imageName# image: #newImageUrl##imageName# newImagePath:#newImagePath#<br/>
		</cfif>

		<!--- See if the media already exists. This will return a numeric value of the mediaId. If it does not exist, it will return a 0 --->
		<cfscript>
			cfinvoke(component=application.blog.media, method="getPostEnclosureMediaIdByUrl", returnvariable="mediaId") {
				cfinvokeargument(name="postId", value=postId);
				cfinvokeargument(name="mediaUrl", value="#newImageUrl##imageName#");
			}
		</cfscript>
		<cfif debug>
			mediaId: #mediaId#<br/>
		</cfif>

		<cfscript>
			if (mediaId gt 0 and len(imageName)) {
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
			// Update the post with the rest of the post data.
			cfinvoke(component=application.blog.posts, method="savePost", returnvariable="postId") {
				cfinvokeargument(name="postId", value=postId);
				cfinvokeargument(name="author", value="1");
				cfinvokeargument(name="title", value=title);
				cfinvokeargument(name="description", value=left(StringUtilsObj.removeTag(str=body, tag='postData'), 125));
				cfinvokeargument(name="post", value=StringUtilsObj.removeTag(str=body, tag='postData'));
				cfinvokeargument(name="mediaId", value=mediaId);
				cfinvokeargument(name="numViews", value=views);
				cfinvokeargument(name="datePosted", value=posted);
				cfinvokeargument(name="released", value="1");
				cfinvokeargument(name="emailSubscriber", value="false");
			}
		</cfscript>

	</cfoutput>

	<cfif debug><cfdump var="#getBlogCfcPosts#"></cfif>

	<cfwddx
		action="cfml2wddx"
		input="#getBlogCfcPosts#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataName#.txt" output="#blogDataXml#">
</cfif>
	
<!---****************************************************************************************
Post Categories
*****************************************************************************************--->
<cfif process eq 'all' or process eq 'postCategory'>
	<cfscript>
		dataName = "getBlogCfcPostCategories";
		getBlogCfcPostCategories = queryExecute("SELECT 
			[categoryidfk]
			,[entryidfk]
	  FROM [tblblogentriescategories]", {}, { datasource = sourceDsn });
	</cfscript>

	<!--- Loop through the post categories --->
	<cfoutput query="getBlogCfcPostCategories">
		<cftry>
			<!--- Get the BlogCfc post title --->
			<cfscript>
				postTitle = getBlogCfcPostTitleById(entryidfk);
				// Get the Galaxie postId by the title. This returns an array.
				getPost = application.blog.posts.getPosts(title=postTitle);
				// Get the category title
				blogCfcCategoryTitle = getBlogCfcCategoryById(categoryidfk);
				// Note: this will either update or insert the category and returns the categoryId
				categoryId = application.blog.categories.saveCategory(category=blogCfcCategoryTitle);
			</cfscript>

			<cfif debug>
				getPost[1]["PostId"]: #getPost[1]["PostId"]# categoryId: #categoryId#<br/>
			</cfif>
			<!--- Assign the category to the post --->
			<cfset assignCategoryToPost = application.blog.categories.assignCategory(postId=getPost[1]["PostId"], categoryId=categoryId)>	
		<cfcatch type="any">
			<cfif debug>This post is not defined.<br/></cfif>
		</cfcatch>
		</cftry>
	</cfoutput>

	<cfif debug><cfdump var="#getBlogCfcPostCategories#"></cfif>

	<cfwddx
		action="cfml2wddx"
		input="#getBlogCfcPostCategories#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataName#.txt" output="#blogDataXml#">
</cfif>		
<!---****************************************************************************************
Related Entries
*****************************************************************************************--->
<cfif process eq 'all' or process eq 'relatedPost'>	
	<cfscript>
		dataName = "getBlogCfcRelatedPosts";
		getBlogCfcRelatedPosts = queryExecute("SELECT [entryid]
		  ,[relatedid]
		FROM [tblblogentriesrelated]", {}, { datasource = sourceDsn });
	</cfscript>

	<cfoutput query="getBlogCfcRelatedPosts">

		<!--- Get the post title --->
		<cfscript>
			blogCfcPostTitle = getBlogCfcPostTitleById(entryid);
			// Get the related post title
			blogCfcRelatedPostTitle = getBlogCfcPostTitleById(relatedid);
			// Get the postId
			getPostId = application.blog.posts.getPosts(title=blogCfcPostTitle);
			// And the related postId
			getRelatedPostId = application.blog.posts.getPosts(title=blogCfcRelatedPostTitle);
			// Save the related posts
			relatedPosts = application.blog.posts.saveRelatedPosts(getPostId[1]["PostId"], getRelatedPostId[1]["PostId"]);
		</cfscript>

	</cfoutput>
</cfif>		
<!---****************************************************************************************
Comments
*****************************************************************************************--->
<cfif process eq 'all' or process eq 'comment'>
	<cfscript>
		dataName = "getBlogCfcPostComments";
		getBlogCfcPostComments = queryExecute("SELECT [id]
		  ,[entryidfk]
		  ,[name]
		  ,[email]
		  ,[comment]
		  ,[posted]
		  ,[subscribe]
		  ,[website]
		  ,[moderated]
		  ,[subscribeonly]
		  ,[killcomment]
	  FROM [tblblogcomments]", {}, { datasource = sourceDsn });
	</cfscript>

	<cfoutput query="getBlogCfcPostComments">

		<!--- Get the post title --->
		<cfscript>
			blogCfcPostTitle = getBlogCfcPostTitleById(entryidfk);
			// Get the postId
			getPostId = application.blog.posts.getPosts(title=blogCfcPostTitle);
		</cfscript>

		<cfif arrayLen(getPostId)>
			<!--- See if the comment exists. This gets the comment to the millisecond. --->
			<cfset getComment = application.blog.comments.getCommentByDate(datePosted=posted)>
			comment: #comment# blogCfcPostTitle: #blogCfcPostTitle# postId: #getPostId[1]["PostId"]# posted: #posted#<br/>
			<cfdump var="#getComment#" label="getComment">

			<cfif not arrayLen(getComment) and len(comment)>
				Inserting comment<br/>
				<!--- Save the comment --->
				<cfscript>
					cfinvoke(component=application.blog.comments, method="addComment", returnvariable="addComment") {
						cfinvokeargument(name="postId", value=getPostId[1]['PostId']);
						cfinvokeargument(name="name", value=name);
						cfinvokeargument(name="email", value=email);
						cfinvokeargument(name="website", value=website);
						cfinvokeargument(name="comments", value=comment);
						cfinvokeargument(name="subscribe", value="false");
						cfinvokeargument(name="overrideModeration", value="true");
						cfinvokeargument(name="sendEmail", value="false");
						cfinvokeargument(name="datePosted", value=posted);
						cfinvokeargument(name="showPendingPosts", value="true");
						// The posts made by this template are not yet approved
					}
				</cfscript>
			</cfif>

		</cfif>

	</cfoutput>

	<cfif debug><cfdump var="#getBlogCfcPostComments#"></cfif>

	<cfwddx
		action="cfml2wddx"
		input="#getBlogCfcPostComments#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataName#.txt" output="#blogDataXml#">
</cfif>
<!---****************************************************************************************
Subscribers
*****************************************************************************************--->
<cfif process eq 'all' or process eq 'subscriber'>
	<cfscript>
		dataName = "getBlogCfcSubscribers";
		getBlogCfcSubscribers = queryExecute("SELECT [email]
		  ,[token]
		  ,[blog]
		  ,[verified]
		FROM [tblblogsubscribers]", {}, { datasource = sourceDsn });
	</cfscript>

	<cfif debug><cfdump var="#getBlogCfcSubscribers#"></cfif>

	<cfoutput query="getBlogCfcSubscribers">
		<!--- Add the subscribers. --->
		<cfset addSubscriber = application.blog.comments.addSubscriber(email=#email#)>
		<!---email: #email# addSubscriber: #addSubscriber#<br/>--->
	</cfoutput>

	<cfwddx
		action="cfml2wddx"
		input="#getBlogCfcSubscribers#"
		output="blogDataXml"
		/>

	<cffile action="write" file="#destination#/#dataName#.txt" output="#blogDataXml#">
</cfif>
<!---****************************************************************************************
Helper functions
*****************************************************************************************--->	
	
<!--- Post functions --->
<cfscript>
	string function getBlogCfcPostTitleById(required string blogCfcPostId hint="Pass in the BlogCfc tblblogentries id.") output="false" hint="Gets the post title by the post.id" {
		Data = queryExecute("SELECT
			[id],
			[title]
		FROM [tblblogentries]
		WHERE id = :blogCfcPostId", { blogCfcPostId = { value = arguments.blogCfcPostId, cfsqltype = "varchar" } }, { datasource = sourceDsn });
		return Data.title;
	}

	// Category functions
	string function getBlogCfcCategoryById(required string blogCfcCategoryId hint="Pass in the BlogCfc tblblogentries id.") output="false" hint="Gets the category name by the category.id" {
		Data = queryExecute("SELECT 
			[categoryid]
			,[categoryname]
			,[categoryalias]
		FROM [tblblogcategories]
		WHERE categoryid = :blogCfcCategoryId", { blogCfcCategoryId = { value = arguments.blogCfcCategoryId, cfsqltype = "varchar" } }, { datasource = sourceDsn });
		return Data.categoryname;
	}

</cfscript>