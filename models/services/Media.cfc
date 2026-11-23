<cfcomponent displayName="Media" extends="GalaxieService" output="true" hint="Media, enclosures, videos, maps and carousels. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.media.">

				
	<cffunction name="removeAllEnclosures" access="public" output="false" returnformat="json"
			hint="This removes all post enclosures from a post. This function is not used yet">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="postId" default="" required="yes">
		
		<!--- Error params --->
		<cfparam name="local.error" default="false" type="boolean">
		<cfparam name="local.errorMessage" default="" type="string">
			
		<cfset debug = false>
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfreturn serializeJSON(false)>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
		
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!---<cfoutput>arguments.externalUrl: #arguments.externalUrl#</cfoutput>--->
			
		<cfif application.Udf.isLoggedIn()>
			
			<cftransaction>
				<!--- Load the entity. --->
				<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
				<!--- Set the enclosureMedia column. Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef --->
				<cfset PostDbObj.setEnclosureMedia(javaCast("null",""))>
				<!--- Set the enclosureMap column to null. --->
				<cfset PostDbObj.setEnclosureMap(javaCast("null",""))>
				<!---And set the enclosureCarousel to null--->
				<cfset PostDbObj.setEnclosureCarousel(javaCast("null",""))>
				
				<!--- Save the Post. --->
				<cfset EntitySave(PostDbObj)>
			</cftransaction>
			
			<cfreturn arguments.postId>
		<cfelse>
			<cfreturn 0>
		</cfif>
					
	</cffunction>
				
	<!---******************************************************************************************************** 
		Media functions
	*********************************************************************************************************--->
				
	<cffunction name="getPostEnclosureMediaIdByUrl" access="public" returnType="numeric" output="false"
			hint="Used to determine if the media exists by a given postId and url. Used on media uploads to determine if we should update the media record or insert a new one.">
		<cfargument name="postId" type="numeric" required="true">
		<cfargument name="mediaUrl" type="string" required="true">
	
		<!--- Get the current enclosure for this post --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- Traverse Media object to get the MediaId. --->
				Enclosure.MediaId as MediaId,
				Enclosure.MediaUrl as MediaUrl
			)
			FROM Post as Post 
			<!--- Assets is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			WHERE 0=0
				AND Post.PostId = <cfqueryparam value="#arguments.postId#">	
				AND Enclosure.MediaUrl = <cfqueryparam value="#arguments.mediaUrl#">	
				AND Enclosure.MediaId <> ''
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		<cfelse>
			<cfset mediaId = 0>
		</cfif>

		<!--- Return it --->
		<cfreturn mediaId>

	</cffunction>

	<cffunction name="getPageCollectionEnclosureMediaIdByUrl" access="public" returnType="numeric" output="false"
			hint="Same as getPostEnclosureMediaIdByUrl, but for a Page Collection's hero enclosure instead of a Post's.">
		<cfargument name="pageCollectionId" type="numeric" required="true">
		<cfargument name="mediaUrl" type="string" required="true">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Enclosure.MediaId as MediaId,
				Enclosure.MediaUrl as MediaUrl
			)
			FROM PageCollection as PageCollection
			LEFT JOIN PageCollection.EnclosureMedia as Enclosure
			WHERE 0=0
				AND PageCollection.PageCollectionId = <cfqueryparam value="#arguments.pageCollectionId#">
				AND Enclosure.MediaUrl = <cfqueryparam value="#arguments.mediaUrl#">
				AND Enclosure.MediaId <> ''
		</cfquery>

		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		<cfelse>
			<cfset mediaId = 0>
		</cfif>

		<cfreturn mediaId>

	</cffunction>

	<cffunction name="getEnclosureMediaIdByPostId" access="public" returnType="numeric" output="false"
			hint="This returns the mediaId of the post enclosure">
		<cfargument name="postId" type="numeric" required="true">
	
		<!--- Get the current enclosure for this post --->
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- Traverse Media object to get the MediaId. --->
				Enclosure.MediaId as MediaId
			)
			FROM Post as Post 
			<!--- Assets is the psuedo object based key in Post.cfc that points to the Media table. --->
			LEFT JOIN Post.EnclosureMedia as Enclosure
			WHERE 0=0
				AND Post.PostId = <cfqueryparam value="#arguments.postId#">	
				AND Enclosure.MediaId <> ''
		</cfquery>
			
		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		<cfelse>
			<cfset mediaId = 0>
		</cfif>
			
		<!--- Return it --->
		<cfreturn mediaId>
			
	</cffunction>
			
	<cffunction name="getMediaUrlByMediaId" access="public" returnType="string" output="false"
			hint="Extract the media URL for a given mediaId">
		<cfargument name="mediaId" type="numeric" required="true">
			
		<cfparam name="local.mediaUrl" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				MediaUrl as MediaUrl,
				MediaThumbnailUrl as MediaThumbnailUrl
			)

			FROM Media
			WHERE MediaId = <cfqueryparam value="#arguments.mediaId#" cfsqltype="integer">
		</cfquery>
			
		<!--- Return it --->
		<cfif arrayLen(Data)>
			<cfset mediaUrl = Data[1]["MediaUrl"]>
		</cfif>
		<cfreturn mediaUrl>
			
	</cffunction>
			
	<cffunction name="getMediaIdByMediaUrl" access="public" returnType="string" output="false"
			hint="Extract the mediaId by the media URL. This is used to determine if we have media in our system prior to playing it using the galaxiePlayer.cfm template. We need to make sure that we are only playing videos that we have in the media table, otherwise, bad actors can use the videoUrl to host bad stuff, like porn.">
		<cfargument name="mediaUrl" type="string" required="true">
			
		<cfparam name="local.mediaId" default="">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				MediaId as MediaId,
				MediaUrl as MediaUrl,
				MediaThumbnailUrl as MediaThumbnailUrl
			)
			FROM Media

			WHERE MediaUrl = <cfqueryparam value="#arguments.mediaUrl#" cfsqltype="integer">
		</cfquery>
			
		<!--- Return it --->
		<cfif arrayLen(Data)>
			<cfset mediaId = Data[1]["MediaId"]>
		</cfif>
		<cfreturn mediaId>
			
	</cffunction>
			
	<cffunction name="getEnclosureUrlFromMediaPath" access="public" returnType="string" output="false"
			hint="Helper function to extract the enclosures mediaUrl from the mediaPath.">
		<cfargument name="mediaPath" type="string" required="true">
		<cfargument name="returnAbsolutePath" type="boolean" required="false" default="true" hint="If set to true, this only returns the absolute path minus the domain name (ie https://www.google.com)">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var enclosureUrl = "">
			
		<cfparam name="enclosureUrl" default="">
		
		<!--- Note: the getFileFromPath is a native ColdFusion function. --->
		<cfif arguments.returnAbsolutePath>
			<cfset enclosureUrl = application.baseUrl & "/enclosures/" & getFileFromPath(arguments.mediaPath)>
		<cfelse>
			<cfset enclosureUrl = application.baseUrl & "/enclosures/" & arguments.mediaPath>
		</cfif>
			
		<cfreturn enclosureUrl>
			
	</cffunction>
		
	<cffunction name="getPostMedia" access="public" returnType="array" output="false"
			hint="Gets all of the media for a given post. The other functions just return the enclosure record.">
		<cfargument name="postId" type="string" required="true">
			

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				<!--- The PostMedia.MediaRef is an ORM obect that we are traversing to get the featured image from. This data is in the Media table and has a many to many relationship, but since there is only one featured image, there won't be duplicate records here. --->
				PostAssets.MediaRef.MediaId as MediaId,
				PostAssets.MediaRef.MediaHeight as MediaHeight,
				PostAssets.MediaRef.MediaTypeRef.MediaType as MediaType,
				PostAssets.MediaRef.MimeTypeRef.MimeType as MimeType,
				PostAssets.MediaRef.MediaTitle as MediaTitle,
				PostAssets.MediaRef.MediaWidth as MediaWidth,
				PostAssets.MediaRef.MediaHeight as MediaHeight,
				PostAssets.MediaRef.MediaPath as MediaPath,
				PostAssets.MediaRef.MediaUrl as MediaUrl)
			FROM Post as Post 
			LEFT JOIN Post.PostAssets as PostAssets
			WHERE 0=0
				AND Post.PostId = <cfqueryparam value="#arguments.postId#">
				AND MediaId <> ''
		</cfquery>
		
		<cfreturn Data>
			
	</cffunction>
		
	<cffunction name="insertMediaRecord" access="public" returnType="string" output="false"
			hint="Inserts a media database record after a file upload">
		<cfargument name="mediaPath" type="string" required="true">
		<cfargument name="mediaUrl" type="string" required="true">
		<cfargument name="mediaThumbnailUrl" type="string" default="" required="false">
		<cfargument name="mediaType" type="string" required="true">
		<!--- Optional args --->
		<!--- Mime types may not be available for external links --->
		<cfargument name="mimeType" type="string" default="" required="false">
		<cfargument name="enclosure" type="boolean" default="false" required="false">
		<cfargument name="mediaTitle" type="string" default="" required="false">
		<cfargument name="mediaHeight" type="string" default="" required="false">
		<cfargument name="mediaWidth" type="string" default="" required="false">
		<cfargument name="mediaSize" type="string" default="" required="false">
		<cfargument name="providerVideoId" type="string" default="" required="false">
		<!--- Media can be placed into either a comment or a post - or, for the same enclosure system reused on
		a Page Collection's hero, a page collection. Mutually exclusive with postId. --->
		<cfargument name="postId"  default="" required="false">
		<cfargument name="commentId" default="" required="false">
		<cfargument name="pageCollectionId" default="" required="false">

		<cftransaction>

			<!--- Load the media type and media ORM database objects. --->
			<cfif len(arguments.mediaType)>
				<cfset MediaTypeDbObj = entityLoad("MediaType", { MediaTypeStrId = arguments.mediaType }, "true" )>
			</cfif>
			<!--- Load the mime type --->
			<cfif len(arguments.mimeType)>
				<cfset MimeTypeDbObj = entityLoad("MimeType", { MimeType = arguments.mimeType }, "true" )>
			</cfif>
			<!--- If this is an enclosure, load the post or page collection object --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<cfelseif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
			</cfif>

			<!--- ************************* Save the data into the database ************************* --->
			<!--- Instantiate the media object --->
			<cfset MediaDbObj = entityNew("Media")>
			<cfif arguments.mediaType neq "">
				<cfset MediaDbObj.setMediaTypeRef(MediaTypeDbObj)>
			</cfif>
			<!--- The mime type may be coming in incorrectly and is not being properly loaded in the code above. Check on next version. --->
			<cfif len(arguments.mimeType) and isDefined("MimeTypeDbObj")>
				<cfset MediaDbObj.setMimeTypeRef(MimeTypeDbObj)>
			</cfif>
			<cfset MediaDbObj.setMediaTitle(arguments.mediaTitle)>
			<cfset MediaDbObj.setMediaPath(arguments.mediaPath)><!---destination & UploadFileObj.serverFile--->
			<cfset MediaDbObj.setMediaUrl(arguments.mediaUrl)><!---imageUrl--->
			<cfset MediaDbObj.setMediaThumbnailUrl(arguments.mediaThumbnailUrl)><!---imageUrl--->
			<cfset MediaDbObj.setMediaHeight(arguments.mediaHeight)><!---imageInfo.height--->
			<cfset MediaDbObj.setMediaWidth(arguments.mediaWidth)><!---imageInfo.width--->
			<cfset MediaDbObj.setMediaSize(arguments.mediaSize)><!---UploadFileObj.filesize--->
			<cfset MediaDbObj.setProviderVideoId(arguments.providerVideoId)>
			<cfset MediaDbObj.setDate(application.blog.blogNow())>

			<!--- Save the postId and commentId into the junction tables if they were supplied. --->

			<!--- Save the postId into the junction table when updating a post. --->
			<cfif len(arguments.postId)>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
				<!--- If this is an enclosure, populate the enclosure column with the mediaId --->
				<cfif arguments.enclosure>
					<!--- Set the enclosureMedia column. Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef --->
					<cfset PostDbObj.setEnclosureMedia(MediaDbObj)>
					<!--- Last hero wins (applyLastHeroWins): a new picture or video takes the place of every other hero. --->
					<cfset variables.blog.posts.applyLastHeroWins(PostDbObj, "media")>
				</cfif>
					
				<!--- Create a new PostMedia entity --->
				<cfset PostMediaDbObj = entityNew("PostMedia")>
				<!--- Set data in the post media table --->
				<cfset PostMediaDbObj.setPostRef(PostDbObj)>
				<cfset PostMediaDbObj.setMediaRef(MediaDbObj)>
				<cfset PostMediaDbObj.setDate(application.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(PostMediaDbObj)>
			</cfif>
					
			<!--- Save the commentId into the junction table when updating a comment. --->
			<cfif len(arguments.commentId)>
				<!--- Load the comment entity --->
				<cfset CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" )>
				<!--- Create a new CommentMedia entity --->
				<cfset CommentMediaDbObj = entityNew("CommentMedia")>
				<!--- Set data --->
				<cfset CommentMediaDbObj.setCommentRef(CommentDbObj)>
				<cfset CommentMediaDbObj.setMediaRef(MediaDbObj)>
				<cfset CommentMediaDbObj.setDate(application.blog.blogNow())>
				<!--- Save it --->
				<cfset EntitySave(CommentMediaDbObj)>
			</cfif>

			<!--- Set the enclosure directly on the page collection - no junction table needed, a hero is always
			exactly one media/map/carousel (unlike Post's PostMedia, which tracks a whole gallery per post). --->
			<cfif len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
				<cfif arguments.enclosure>
					<cfset PageCollectionDbObj.setEnclosureMedia(MediaDbObj)>
					<cfset PageCollectionDbObj.setEnclosureMap(javaCast("null",""))>
					<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
				</cfif>
				<cfset EntitySave(PageCollectionDbObj)>
			</cfif>

			<!--- Save the post object if the postId was sent in --->
			<cfif len(arguments.postId) gt 0>
				<cfset EntitySave(PostDbObj)>
			</cfif>
			<!--- Save the media entity. --->
			<cfset EntitySave(MediaDbObj)>

		</cftransaction>

		<!--- And return the MediaId --->
		<cfreturn MediaDbObj.getMediaId()>
	
	</cffunction>
				
	<cffunction name="updateMediaRecord" access="public" returnType="string" output="false"
			hint="Updates a media database record after a file upload or a url to an external image source has been provided.">
		<!--- The mediaId argument is the only required argument. All other args are not required. --->
		<cfargument name="mediaId" type="string" required="true">
		<!--- Non required args --->
		<cfargument name="mediaPath" type="string" default="" required="false">
		<cfargument name="mediaUrl" type="string" default="" required="false">
		<cfargument name="mediaThumbnailUrl" type="string" default="" required="false">
		<cfargument name="mediaType" type="string" default="" required="false">
		<!--- Optional args --->
		<cfargument name="mimeType" type="string" default="" required="false">
		<cfargument name="enclosure" type="boolean" default="false" required="false">
		<cfargument name="mediaTitle" type="string" default="" required="false">
		<cfargument name="mediaWidth" type="string" default="" required="false">
		<cfargument name="mediaHeight" type="string" default="" required="false">
		<cfargument name="mediaSize" type="string" default="" required="false">
		<!--- Video captions and cover --->
		<cfargument name="mediaVideoCoverUrl" type="string" default="" required="false">
		<cfargument name="mediaVideoVttFileUrl" type="string" default="" required="false">
		<cfargument name="providerVideoId" type="string" default="" required="false">
		<!--- Media can be placed into either a comment or a post - or, for the same enclosure system reused on
		a Page Collection's hero, a page collection. Mutually exclusive with postId. --->
		<cfargument name="postId"  default="" required="false">
		<cfargument name="commentId" default="" required="false">
		<cfargument name="pageCollectionId" default="" required="false">

		<cftransaction>

			<!--- Load the media type and media ORM database objects if the arguments are present. --->
			<cfif len(arguments.MediaType) gt 0>
				<cfset MediaTypeObj = entityLoad("MediaType", { MediaTypeStrId = arguments.mediaType }, "true" )>
			</cfif>
			<!--- Load the mime type --->
			<cfif len(arguments.mimeType) gt 0>
				<cfset MimeTypeDbObj = entityLoad("MimeType", { MimeType = arguments.mimeType }, "true" )>
			</cfif>
			<!--- If this is an enclosure, load the post or page collection object --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
			<cfelseif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
			</cfif>

			<!--- ************************* Save the data into the database ************************* --->
			<!--- Instantiate the media object --->
			<cfset MediaDbObj = entityLoad("Media", { MediaId = arguments.mediaId }, "true" )>
			<cfif len(arguments.MediaType) gt 0 and isDefined("MediaTypeObj")> 
				<cfset MediaDbObj.setMediaTypeRef(MediaTypeObj)>
			</cfif>
			<cfif len(arguments.mimeType) gt 0 and isDefined("MimeTypeDbObj")> 
				<cfset MediaDbObj.setMimeTypeRef(MimeTypeDbObj)>
			</cfif>
			<cfif len(arguments.mediaTitle) gt 0>
				<cfset MediaDbObj.setMediaTitle(arguments.mediaTitle)>
			</cfif>
			<cfif len(arguments.mediaPath) gt 0>
				<cfset MediaDbObj.setMediaPath(arguments.mediaPath)>
			</cfif>
			<cfif len(arguments.mediaUrl) gt 0>
				<cfset MediaDbObj.setMediaUrl(arguments.mediaUrl)>
			</cfif>
			<cfif len(arguments.mediaThumbnailUrl) gt 0>
				<cfset MediaDbObj.setMediaThumbnailUrl(arguments.mediaThumbnailUrl)>
			</cfif>
			<cfif len(arguments.mediaHeight) gt 0>
				<cfset MediaDbObj.setMediaHeight(arguments.mediaHeight)><!---imageInfo.height--->
			</cfif>
			<cfif len(arguments.mediaWidth) gt 0>
				<cfset MediaDbObj.setMediaWidth(arguments.mediaWidth)><!---imageInfo.width--->
			</cfif>
			<cfif len(arguments.mediaSize) gt 0>
				<cfset MediaDbObj.setMediaSize(arguments.mediaSize)><!---UploadFileObj.filesize--->
			</cfif>
			<!--- Video captions and image cover --->
			<cfif len(arguments.mediaVideoCoverUrl) gt 0>
				<cfset MediaDbObj.setMediaVideoCoverUrl(arguments.mediaVideoCoverUrl)>
			</cfif>
			<cfif len(arguments.mediaVideoVttFileUrl) gt 0>
				<cfset MediaDbObj.setMediaVideoVttFileUrl(arguments.mediaVideoVttFileUrl)>
			</cfif>
			<cfif len(arguments.providerVideoId) gt 0>
				<cfset MediaDbObj.setProviderVideoId(arguments.providerVideoId)>
			</cfif>
			<cfset MediaDbObj.setDate(application.blog.blogNow())>

			<!--- Save the postId and commentId into the junction tables if they were supplied. --->

			<!--- Save the postId into the junction table when updating a post. --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
				<!--- If this is an enclosure, populate the enclosure column with the mediaId --->
				<!--- Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef --->
				<cfset PostDbObj.setEnclosureMedia(MediaDbObj)>
				<!--- Last hero wins (applyLastHeroWins): a new picture or video takes the place of every other hero. --->
				<cfset variables.blog.posts.applyLastHeroWins(PostDbObj, "media")>
			</cfif>

			<!--- Same enclosure handling for a page collection hero - no junction table, always exactly one. --->
			<cfif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset PageCollectionDbObj.setEnclosureMedia(MediaDbObj)>
				<cfset PageCollectionDbObj.setEnclosureMap(javaCast("null",""))>
				<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
			</cfif>

			<!--- Save the post object if this is an enclosure --->
			<cfif arguments.enclosure and arguments.postId neq ''>
				<cfset EntitySave(PostDbObj)>
			</cfif>
			<!--- Save the page collection object if this is an enclosure --->
			<cfif arguments.enclosure and len(arguments.pageCollectionId)>
				<cfset EntitySave(PageCollectionDbObj)>
			</cfif>
			<!--- Save the media entity. --->
			<cfset EntitySave(MediaDbObj)>

		</cftransaction>

		<!--- And return the MediaId --->
		<cfreturn MediaDbObj.getMediaId()>

	</cffunction>

	<!---********************************************************************************************************
		Media Helpers
	*********************************************************************************************************--->
				
	<cffunction name="getMediaTypeByVideoProvider" access="public" returnType="string" output="false"
			hint="Determines the media type record for a video provider (i.e. Vimeo or YouTube)">
		<cfargument name="provider" type="string" required="true" hint="Either Vimeo or youTube.">
		<cfargument name="returnType" type="string" default="mediaTypeStrId" required="false" hint="mediaTypeStrId, mediaType">
			
		<!--- Translate the provider into the string we have in the MediaType table --->
		<cfswitch expression="#arguments.provider#">
			<cfcase value="youtube">
				<cfset mediaTypeStrId = "youTube">
				<cfset mediaTypeId = "Video - YouTube URL">
			</cfcase>
			<cfcase value="vimeo">
				<cfset mediaTypeStrId = "vimeo">
				<cfset mediaTypeId = "Video - Vimeo URL">
			</cfcase>
		</cfswitch>
				
		<!--- Return it --->
		<cfswitch expression="#returnType#">
			<cfcase value="mediaTypeStrId">
				<cfreturn mediaTypeStrId>
			</cfcase>
			<cfcase value="mediaType">
				<cfreturn mediaType>
			</cfcase>
		</cfswitch>
			
	</cffunction>
			
	<cffunction name="getYouTubeVideoId" returnType="string" 
			hint="Function to get the YouTube ID. This should work for most URL's. Gregory Alexander modified an approach suggested by Ray Camden">
		<cfargument name="youTubeUrl" default="" required="yes">

		<!---Check to see if this is a short YouTube URL (http://youtu.be/f89niPP64Hg) --->
		<cfif listGetAt(arguments.youTubeUrl, 2, '/') eq 'youtu.be'>
			<cfset youTubeId = listLast(arguments.youTubeUrl, '/')>
		<cfelse>
			<cfset youTubeId = reReplaceNoCase(arguments.youTubeUrl, ".*?v=([a-z0-9\-_]+).*","\1")>
		</cfif>

		<cfreturn youTubeId>

	</cffunction>
			
	<cffunction name="getVimeoVideoId" returnType="string" 
			hint="Function to get the Vimeo ID. This should work for most URL's. This gets all of the numeric values in a string">
		<cfargument name="vimeoUrl" default="" required="yes">

		<cfset arrUrl = rematch("[\d]+",arguments.vimeoUrl)>

		<cfreturn arrUrl[1]>

	</cffunction>
			
	<!---******************************************************************************************************** 
		Map functions
	*********************************************************************************************************--->
			
	<cffunction name="getMapProviderIdByProviderStr" access="public" returnType="string" output="false"
			hint="Determines the MapProviderId by a provider (i.e. Bing or Google)">
		<cfargument name="provider" type="string" required="true" hint="Either Vimeo or youTube.">
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				MapProviderId 
				)
			FROM MapProvider as MapProvider 
			WHERE 0=0
				AND MapProvider.MapProvider = <cfqueryparam value="#arguments.provider#">
		</cfquery>
		
		<cfreturn Data[1]["MapProviderId"]>
			
	</cffunction>
			
	<cffunction name="getMapRoutesByMapId" access="public" returnType="array" output="false"
			hint="Get's the routes for a given map id">
		<cfargument name="mapId" type="string" required="true" hint="Pass in the map id.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var MapDbObj = "">
			
		<!--- Load the map entity. We need to do this as using a cfqueryparam does not work when using values for a primary or a foriegn key. --->
		<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>

		<!--- Get the routes --->
		<cfquery name="Data" dbtype="hql"> 
			SELECT new Map (
				MapRoute.MapRef.MapId as MapId,
				MapRoute.MapRef.MapProviderRef.MapProviderId as MapProviderId,
				MapRoute.MapRef.MapProviderRef.MapProvider as MapProvider,
				MapRoute.MapRouteId as MapRouteId,
				MapRoute.Location as Location,
				MapRoute.MapRef.Zoom as Zoom, 
				MapRoute.MapRef.OutlineMap as OutlineMap, 
				MapRoute.MapRef.HasMapRoutes as HasMapRoutes, 
				MapRoute.MapRef.CustomMarkerUrl as CustomMarkerUrl, 
				MapRoute.GeoCoordinates as GeoCoordinates,
				MapRoute.Latitude as Latitude,
				MapRoute.Longitude as Longitude,
				<!--- The camera positions are not available with routes --->
				'' as TopLeftLatitude,
				'' as TopLeftLongitude,
				'' as BottomRightLatitude,
				'' as BottomRightLongitude 
			)
			FROM MapRoute as MapRoute
			WHERE 
				MapRoute.MapRef = #MapDbObj.getMapId()#
		</cfquery>
			
		<cfreturn Data>
			
	</cffunction>
			
	<cffunction name="getMapByMapId" access="public" returnType="any" output="false"
			hint="Get's the map for a given map id">
		<cfargument name="mapId" type="string" required="true" hint="Pass in the map id.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">
		<cfset var MapArray = "">
		<cfset var MapDbObj = "">
		<cfset var MapStruct = "">
		<cfset var i = "">
		<cfset var mapRow = "">
			
		<!--- Load the map entity. We need to do this as using a cfqueryparam does not work when using values for a primary or a foriegn key. --->
		<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>
			
		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Map.MapId as MapId,
				MapProviderRef.MapProvider as MapProvider,
				<!--- MapTypeRef.MapType as MapType, (this is causing errors after v4.13+--->
				'satellite_road_labels' as MapType,
				PostRef.PostId as PostId,
				Map.HasMapRoutes as HasMapRoutes,
				Map.MapName as MapName,
				Map.MapTitle as MapTitle,
				Map.Location as Location,
				Map.GeoCoordinates as GeoCoordinates,
				Map.Latitude as Latitude,
				Map.Longitude as Longitude,
				<!--- These properties may not be defined in the db. --->
				Map.TopLeftLatitude as TopLeftLatitude,
				Map.TopLeftLongitude as TopLeftLongitude,
				Map.BottomRightLatitude as BottomRightLatitude,
				Map.BottomRightLongitude as BottomRightLongitude,
				<!--- User defined properties --->
				Map.Zoom as Zoom,
				Map.OutlineMap as OutlineMap,
				Map.CustomMarkerUrl as CustomMarkerUrl
			)
			FROM Map as Map
			WHERE 0=0
				AND Map.MapId = #MapDbObj.getMapId()#
		</cfquery>
			
		<!--- **********************************************************************************************
			Create the MapStruct structure. This logic is similiar to the getPost function that returns an array of structures
		*************************************************************************************************--->

		<!--- Create the array that we will place the structure into. --->
		<cfset MapArray = arrayNew(1)>
			
		<!--- Create our final structure --->
		<cfif arrayLen(Data)>
			
			<!--- Loop through the data to set the vars. --->
			<cfloop from="1" to="#arrayLen(Data)#" index="i">
				
				<!--- Create a new struct --->
				<cfset MapStruct = structNew()>

				<!--- Set the values in the structure. --->
				<cfset mapRow = Data[i]>
				<cfset MapStruct["MapId"] = Data[i]["MapId"]>
				<cfset MapStruct["MapProvider"] = Data[i]["MapProvider"]>
				<cfset MapStruct["MapType"] = Data[i]["MapType"]>
				<cfset MapStruct["PostId"] = Data[i]["PostId"]>
				<cfset MapStruct["HasMapRoutes"] = Data[i]["HasMapRoutes"]>
				<cfset MapStruct["MapName"] = Data[i]["MapName"]>
				<cfset MapStruct["MapTitle"] = Data[i]["MapTitle"]>
				<cfset MapStruct["Location"] = Data[i]["Location"]>
				<cfset MapStruct["GeoCoordinates"] = Data[i]["GeoCoordinates"]>
				<!--- I did not store the latitude and longitude separately with Bing Maps as all it needed was a comma separated value that I stored in the GeoCoordinates column. However, Azure Maps does not always use the same geo coordinate strucuture, sometimes it wants 'longitude,latidude' and other cases uses 'latitude,longitude' so I am storing both in the database to make it easier to understand what is going on. If the latitude and longitude is not defined, get the values from the geo coordinates which is always stored as latitude, longitude. --->
				<cfif structKeyExists(mapRow, "Latitude")>
					<cfset MapStruct["Latitude"] = Data[i]["Latitude"]>
				<cfelse>
					<!--- The GeoCoordinates will be blank with map routes. Also guard against a GeoCoordinates value that's non-empty but doesn't actually have a first comma-separated part (eg. malformed/incomplete data) - len() alone doesn't catch that and listGetAt() throws if the position isn't there. --->
					<cfif listLen(Data[i]["GeoCoordinates"]) gte 1>
						<cfset MapStruct["Latitude"] = listGetAt(Data[i]["GeoCoordinates"],1)>
					<cfelse>
						<cfset MapStruct["Latitude"] = "">
					</cfif>
				</cfif>
				<cfif structKeyExists(mapRow, "Longitude")>
					<cfset MapStruct["Longitude"] = Data[i]["Longitude"]>
				<cfelse>
					<!--- The GeoCoordinates will be blank with map routes. Also guard against a GeoCoordinates value with no second comma-separated part (eg. malformed/incomplete data) - len() alone doesn't catch that and listGetAt() throws if the position isn't there. --->
					<cfif listLen(Data[i]["GeoCoordinates"]) gte 2>
						<cfset MapStruct["Longitude"] = listGetAt(Data[i]["GeoCoordinates"],2)>
					<cfelse>
						<cfset MapStruct["Longitude"] = "">
					</cfif>
				</cfif>
				<!--- The following columns may be null and I need to replace the null with empty strings. I introduced them with version 4 --->
				<cfif structKeyExists(mapRow, "TopLeftLatitude")>
					<cfset MapStruct["TopLeftLatitude"] = Data[i]["TopLeftLatitude"]>
				<cfelse>
					<cfset MapStruct["TopLeftLatitude"] = "">
				</cfif>
				<cfif structKeyExists(mapRow, "TopLeftLongitude")>
					<cfset MapStruct["TopLeftLongitude"] = Data[i]["TopLeftLongitude"]>
				<cfelse>
					<cfset MapStruct["TopLeftLongitude"] = "">
				</cfif>
				<cfif structKeyExists(mapRow, "BottomRightLatitude")>
					<cfset MapStruct["BottomRightLatitude"] = Data[i]["BottomRightLatitude"]>
				<cfelse>
					<cfset MapStruct["BottomRightLatitude"] = "">
				</cfif>
				<cfif structKeyExists(mapRow, "BottomRightLongitude")>
					<cfset MapStruct["BottomRightLongitude"] = Data[i]["BottomRightLongitude"]>
				<cfelse>
					<cfset MapStruct["BottomRightLongitude"] = "">
				</cfif>
				<!--- User defined properties --->
				<cfset MapStruct["Zoom"] = Data[i]["Zoom"]>
				<cfset MapStruct["OutlineMap"] = Data[i]["OutlineMap"]>
				<cfset MapStruct["CustomMarkerUrl"] = Data[i]["CustomMarkerUrl"]>
					
				<!--- Append the final structure inside of an array. --->
				<cfset arrayAppend(MapArray, MapStruct)>
					
			</cfloop><!---<cfloop from="1" to="#arrayLen(Data)#" index="i">--->
					
		</cfif><!---<cfif arrayLen(Data)>--->
			
		<cfreturn MapArray>
			
	</cffunction>
			
	<cffunction name="saveMap" access="public" returnType="string" output="false"
			hint="Saves a map into the database">
		
		<cfargument name="postId" type="string" required="false" default="" hint="Pass in the postId - mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" type="string" required="false" default="" hint="Pass in the pageCollectionId when this map is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="mapId" type="string" required="false" default="" hint="Pass in the mapId if present">
		<cfargument name="mapName" type="string" required="false" default="" hint="Not used in this version">
		<cfargument name="provider" type="string" required="false" default="Azure Maps" hint="Pass in the provider (Bing Maps is retired on June 2025).">
		<cfargument name="mapAddress" type="string" required="true" default="" hint="Pass in the location or address">
		<cfargument name="mapCoordinates" type="string" required="true" default="" hint="Pass in latitude and longitude separated by a comma">
		<cfargument name="latitude" type="string" required="true" default="" hint="Pass in latitude. Use with Azure maps">
		<cfargument name="longitude" type="string" required="true" default="" hint="Pass in the longitude. Used with Azure maps">
		<cfargument name="mapType" type="string" required="false" default="" hint="Pass in the mapType">
		<cfargument name="mapZoom" type="string" required="false" default="" hint="Pass in zoom level. It is a number between 1 and 19">
		<!--- Optional args --->
		<cfargument name="isEnclosure" type="string" required="false" default="" hint="We need to know if this map will be used for an enclosure or in the post body.">
		<cfargument name="outlineMap" type="boolean" required="false" default="false" hint="This is a boolean value">
		<cfargument name="customMarker" type="string" required="false" default="" hint="Pass in the URL of your custom marker, if any"> 
		
		<cftransaction>
			<!--- Get the provider. We are using Azure Maps right now --->
			<cfset ProviderDbObj = entityLoad("MapProvider", { MapProvider = 'Azure Maps' }, "true" )>
			<!--- And the map type. Our default is aerial --->
			<!--- MapType.MapProviderRef is a plain int column, not a relation, so filter on the provider's id. Passing the entity itself throws a ClassCastException. --->
			<cfset MapTypeDbObj = entityLoad("MapType", { MapType = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" )>
		
			<cfif arguments.mapId neq ''>
				<!--- Load the Map entity --->
				<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>
			<cfelse>
				<!--- Create a new Map entity --->
				<cfset MapDbObj = entityNew("Map")>
			</cfif>
			<!--- Set the values --->
			<cfset MapDbObj.setMapProviderRef(ProviderDbObj)>
			<cfset MapDbObj.setMapTypeRef(MapTypeDbObj)>
			<cfset MapDbObj.setMapName(arguments.mapName)>
			<cfset MapDbObj.setZoom(arguments.mapZoom)>
			<cfset MapDbObj.setLocation(arguments.mapAddress)>
			<cfset MapDbObj.setGeoCoordinates(arguments.mapCoordinates)>
			<cfset MapDbObj.setLatitude(arguments.latitude)> 
			<cfset MapDbObj.setLongitude(arguments.longitude)>
			<cfset MapDbObj.setCustomMarkerUrl(arguments.customMarker)>
			<cfset MapDbObj.setOutlineMap(arguments.outlineMap)>
			<!--- Note: for routes, we don't  need the geocoordinates on the map --->
			<cfset MapDbObj.setDate(application.blog.blogNow())>

			<!--- Finally, save the MapId into the post table. --->
			<cfif arguments.postId neq ''>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
				<!--- Save the PostRef --->
				<cfset MapDbObj.setPostRef(PostDbObj)>
				<!--- If this is an enclosure, remove the media enclosure and set the new map encosure with the map id --->
				<cfif arguments.isEnclosure>
					<!--- Set the enclosureMap. The actual column is Post.EnclosureMapRef. --->
					<cfset PostDbObj.setEnclosureMap(MapDbObj)>
					<!--- Last hero wins (applyLastHeroWins): a map takes the place of every other hero. --->
					<cfset variables.blog.posts.applyLastHeroWins(PostDbObj, "map")>

					<!--- Save it --->
					<cfset EntitySave(PostDbObj)>
				</cfif>
			<cfelseif len(arguments.pageCollectionId)>
				<!--- Same handling for a page collection hero. --->
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
				<cfset MapDbObj.setPageCollectionRef(PageCollectionDbObj)>
				<cfif arguments.isEnclosure>
					<cfset PageCollectionDbObj.setEnclosureMap(MapDbObj)>
					<cfset PageCollectionDbObj.setEnclosureMedia(javaCast("null",""))>
					<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
					<cfset EntitySave(PageCollectionDbObj)>
				</cfif>
			</cfif>
			<!--- Save the map. --->
			<cfset EntitySave(MapDbObj)>
		</cftransaction>

		<!--- Return the mapId --->
		<cfreturn MapDbObj.getMapId()>

	</cffunction>
			
	<cffunction name="saveMapRoute" access="public" returnType="string" output="false"
			hint="Saves a map into the database">
		<cfargument name="mapId" type="string" required="false" default="" hint="Pass in the mapId if present">
		<cfargument name="mapRouteId" type="string" required="false" default="" hint="Pass in the mapRouteId if present">
		<cfargument name="postId" type="string" required="false" default="" hint="Pass in the postId - mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" type="string" required="false" default="" hint="Pass in the pageCollectionId when this map route is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="provider" type="string" required="true" default="Azure Maps" hint="Pass in the provider">
		<cfargument name="isEnclosure" type="boolean" required="true" default="true" hint="We need to determine if this is an enclosure in order to create the proper relationships in the database.">
		<cfargument name="locationGeoCoordinates" type="string" required="false" default="" hint="Pass in the address, and latitude and longitude separated by a comma. The locationGeoCoordinates should be a CF list object. The data should be formatted like so: address_geoCoordinates_address1_geoCoordinates1_address2_geoCoordinates2_ etc">
		<cfargument name="mapType" type="string" required="false" default="" hint="Pass in the map type (i.e. 'road'">
		<cfargument name="mapZoom" type="string" required="false" default="" hint="Pass in selected zoom">
		
		<cftransaction>
			<!--- Get the provider. We are using Azure Maps right now --->
			<cfset ProviderDbObj = entityLoad("MapProvider", { MapProvider = 'Azure Maps' }, "true" )>
			<!--- And the map type. This used to be a hard-coded entityLoadByPK("MapType", 11) ("our default is
			satellite_road_labels") - but MapType ids differ between installs, and on galaxieblog.org there is no id 11, so
			the lookup returned null and every route save failed with "variable [MAPTYPEDBOBJ] doesn't exist" (Lucee
			drops a variable set to null). Look it up the same way saveMap() does - by the style the map was saved with
			and the provider - then fall back to id 11, then to any type for this provider. --->
			<cfset MapTypeDbObj = "">
			<cfif len(arguments.mapType) and isObject(ProviderDbObj)>
				<cfset MapTypeDbObj = entityLoad("MapType", { MapType = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" )>
			</cfif>
			<cfif isNull(MapTypeDbObj) or not isObject(MapTypeDbObj)>
				<cfset MapTypeDbObj = entityLoadByPK("MapType", 11 )>
			</cfif>
			<cfif (isNull(MapTypeDbObj) or not isObject(MapTypeDbObj)) and isObject(ProviderDbObj)>
				<cfset providerMapTypes = entityLoad("MapType", { MapProviderRef = ProviderDbObj.getMapProviderId() })>
				<cfif arrayLen(providerMapTypes)>
					<cfset MapTypeDbObj = providerMapTypes[1]>
				</cfif>
			</cfif>
		
			<cfif arguments.mapId neq ''>
				<!--- Load the Map entity --->
				<cfset MapDbObj = entityLoadByPK("Map", arguments.mapId)>
				<!--- Load the MapRoute entity --->
				<cfset MapRouteDbObj = entityLoad("MapRoute", { MapRef = MapDbObj }, "false" )>
				<!--- And delete the map route records. According to my limited testing, is probably the most efficient way to delete bulk records. --->	
				<cfquery name="deleteMapRoutes" dbtype="hql">
					DELETE MapRoute
					WHERE MapRef = #MapDbObj.getMapId()#
				</cfquery>
			<cfelse>
				<!--- Create a new Map entity --->
				<cfset MapDbObj = entityNew("Map")>
			</cfif> 
			<!--- Set the values --->
			<cfset MapDbObj.setMapProviderRef(ProviderDbObj)>
			<!--- Only when a type was found above - a route still saves and draws without one. --->
			<cfif not isNull(MapTypeDbObj) and isObject(MapTypeDbObj)>
				<cfset MapDbObj.setMapTypeRef(MapTypeDbObj)>
			</cfif>
			<cfset MapDbObj.setHasMapRoutes(true)>

			<!--- location is derived from the map coordinate string --->
			<!--- Note: for routes, we don't need the geocoordinates on the map --->
			<cfset MapDbObj.setDate(application.blog.blogNow())>

			<!--- Save the the routes into the database --->
			<!--- Loop through our custom location geo coordinate object that was sent --->
			<cfloop from="1" to="#listLen(arguments.locationGeoCoordinates, ':')#" index="i">
				<!--- Extract the data from the list. --->
				<cfset geoLocObject = listGetAt(arguments.locationGeoCoordinates, i, ':')> 
				<cfset routeLocation = listGetAt(geoLocObject, 1, '_')>
				<cfset routeLatitude = listGetAt(geoLocObject, 2, '_')>
				<cfset routeLongitude = listGetAt(geoLocObject, 3, '_')>
				<!---<cfoutput>#routeLocation#<br/></cfoutput>--->
				<!--- If this is an enclosure, delete any previous map routes --->

				<cftransaction>
					<cfset MapRouteDbObj = entityNew("MapRoute")>
					<!---Debugging: 
					i:#i# locObject: #locObject# location: #location# latitude: #latitude# longitude: #longitude#<br/>
					--->
					<!--- Set the values --->
					<cfset MapRouteDbObj.setMapRef(MapDbObj)>
					<!--- Loop through the location geocoordinate list that was sent in. --->
					<cfset MapRouteDbObj.setLocation(routeLocation)>
					<cfset MapRouteDbObj.setGeoCoordinates(routeLatitude & ',' & routeLongitude)>
					<!--- Set the latitude and longitude for Azure Maps.  --->
					<cfset MapRouteDbObj.setLatitude(routeLatitude)>
					<cfset MapRouteDbObj.setLongitude(routeLongitude)>
					<cfset MapRouteDbObj.setDate(application.blog.blogNow())>
					<!--- Save it --->
					<cfset EntitySave(MapRouteDbObj)>
				</cftransaction>
			</cfloop>

			
			<!--- The route changed, so drop its cached thumbnail. Renderer rebuilds it on the next view. --->
			<cftry>
				<cfset staleThumbnailFolder = expandPath(application.baseUrl & "/enclosures/thumbnails/maps")>
				<cfif directoryExists(staleThumbnailFolder)><cfdirectory action="list" directory="#staleThumbnailFolder#" filter="map-#MapDbObj.getMapId()#*.png" name="staleThumbnails"><cfloop query="staleThumbnails"><cffile action="delete" file="#staleThumbnailFolder#/#staleThumbnails.name#"></cfloop></cfif>
				<cfcatch type="any"></cfcatch>
			</cftry>

			<!--- Finally, save the MapId into the post table. --->
			<cfif arguments.postId neq ''>
				<!--- Load the post entity --->
				<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>
					
				<!--- Save the PostRef --->
				<cfset MapDbObj.setPostRef(PostDbObj)>
				<!--- If this is an enclosure, remove the media enclosure and set the new map encosure with the map id --->
				<cfif arguments.isEnclosure>
					<!--- Set the enclosureMap. The actual column is Post.EnclosureMapRef --->
					<cfset PostDbObj.setEnclosureMap(MapDbObj)>
					<!--- Last hero wins (applyLastHeroWins): a map takes the place of every other hero. --->
					<cfset variables.blog.posts.applyLastHeroWins(PostDbObj, "map")>
				</cfif>
				<cfset EntitySave(PostDbObj)>
			<cfelseif len(arguments.pageCollectionId)>
				<!--- Same handling for a page collection hero. --->
				<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
				<cfset MapDbObj.setPageCollectionRef(PageCollectionDbObj)>
				<cfif arguments.isEnclosure>
					<cfset PageCollectionDbObj.setEnclosureMap(MapDbObj)>
					<cfset PageCollectionDbObj.setEnclosureMedia(javaCast("null",""))>
					<cfset PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""))>
				</cfif>
				<cfset EntitySave(PageCollectionDbObj)>
			</cfif>
			<!--- Save the map. --->
			<cfset EntitySave(MapDbObj)>
		</cftransaction>

		<!--- Return the mapId --->
		<cfreturn MapDbObj.getMapId()>

	</cffunction>

	<!---****************************************************************************************************
		Carousel functions
	******************************************************************************************************--->
				
	<cffunction name="getCarousel" access="public" returnType="any" output="false"
			hint="Returns the carousel data for a given post">
		<cfargument name="carouselId" required="true">
		<cfargument name="itemIdList" type="string" required="false" default="" hint="Optional, comma-separated CarouselItemIds - when non-empty, only those items are returned (in the given order isn't guaranteed by SQL, callers that care re-sort client side). Added for the hero image pool feature, which shows a deterministic subset of a shared pool carousel rather than every item in it - every existing caller passes nothing and is unaffected.">
		<!--- Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values. --->
		<cfset var Data = "">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				Carousel.CarouselId as CarouselId,
				Carousel.CarouselName as CarouselName,
				Carousel.CarouselTitle as CarouselTitle,
				Carousel.CarouselEffect as CarouselEffect,
				Carousel.CarouselShader as CarouselShader,
				Carousel.CarouselTextShadow as CarouselTextShadow,
				Carousel.CarouselTextShadowColor as CarouselTextShadowColor,
				CarouselItem.CarouselItemId as CarouselItemId,
				CarouselItem.CarouselItemTitle as CarouselItemTitle,
				CarouselItem.CarouselItemTitleFontColor as CarouselItemTitleFontColor,
				CarouselItem.CarouselItemTitleFontSize as CarouselItemTitleFontSize,
				CarouselItem.CarouselItemBody as CarouselItemBody,
				CarouselItem.CarouselItemBodyFontColor as CarouselItemBodyFontColor,
				CarouselItem.CarouselItemBodyFontSize as CarouselItemBodyFontSize,
				CarouselItem.CarouselItemUrl as CarouselItemUrl,
				CarouselItem.MediaRef.MediaUrl as MediaUrl,
				CarouselItem.MediaRef.MediaThumbnailUrl as MediaThumbnailUrl,
				Font.FontId as FontId,
				Font.Font as Font
			)
			FROM
				Carousel as Carousel
				JOIN Carousel.CarouselItems as CarouselItem
				JOIN CarouselItem.CarouselItemTitleFontRef as Font
			WHERE Carousel.CarouselId = <cfqueryparam value="#arguments.carouselId#" cfsqltype="cf_sql_integer">
			<cfif len(arguments.itemIdList)>
				AND CarouselItem.CarouselItemId IN (<cfqueryparam value="#arguments.itemIdList#" cfsqltype="cf_sql_integer" list="true">)
			</cfif>
			<!--- Slides are saved in the order they were picked, so their ids are in that order. Without an ORDER BY, the
			database could return them in any order. --->
			ORDER BY CarouselItem.CarouselItemId
		</cfquery>

		<!--- Return the array. --->
		<cfreturn Data>

	</cffunction>

	<cffunction name="getHeroImagePoolCarouselId" access="public" returnType="string" output="false"
			hint="The blog-wide hero image pool's CarouselId (BlogOption.HeroImagePoolCarouselRef), or '' if no pool has been created yet - the admin UI creates it lazily on first use, so a fresh blog legitimately has none.">
		<cfset var Data = "">

		<cfquery name="Data" dbtype="hql">
			SELECT new Map (
				BlogOption.HeroImagePoolCarouselRef.CarouselId as CarouselId
			)
			FROM
				BlogOption as BlogOption
			WHERE BlogOption.BlogOptionId = 1
		</cfquery>

		<cfif arrayLen(Data) and len(Data[1]["CarouselId"])>
			<cfreturn Data[1]["CarouselId"]>
		<cfelse>
			<cfreturn "">
		</cfif>

	</cffunction>
</cfcomponent>
