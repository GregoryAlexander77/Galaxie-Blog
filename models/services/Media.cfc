component displayName="Media" extends="GalaxieService" output="true" hint="Media, enclosures, videos, maps and carousels. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.media." {

	public function removeAllEnclosures(required any csrfToken="" hint="Pass in the csrfToken", required any postId="") output="false" returnformat="json" hint="This removes all post enclosures from a post. This function is not used yet" {
		// Error params
		param name="local.error" default="false" type="boolean";
		param name="local.errorMessage" default="" type="string";
		debug = false;
		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			return serializeJSON(false);
			// Abort the process if the token is not validated.
			abort;
		}
		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');
		// cfoutputarguments.externalUrl: #arguments.externalUrl#cfoutput
		if (application.Udf.isLoggedIn()) {
			transaction {
				// Load the entity.
				PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
				// Set the enclosureMedia column. Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef
				PostDbObj.setEnclosureMedia(javaCast("null",""));
				// Set the enclosureMap column to null.
				PostDbObj.setEnclosureMap(javaCast("null",""));
				// And set the enclosureCarousel to null
				PostDbObj.setEnclosureCarousel(javaCast("null",""));
				// Save the Post.
				EntitySave(PostDbObj);
			}
			return arguments.postId;
		} else {
			return 0;
		}
	}

	// ********************************************************************************************************
	// 	Media functions
	// *********************************************************************************************************

	public numeric function getPostEnclosureMediaIdByUrl(required numeric postId, required string mediaUrl) output="false" hint="Used to determine if the media exists by a given postId and url. Used on media uploads to determine if we should update the media record or insert a new one." {
		// Get the current enclosure for this post
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map ( ");
			writeOutput(" Enclosure.MediaId as MediaId,
				Enclosure.MediaUrl as MediaUrl
				)
				FROM Post as Post ");
			writeOutput(" LEFT JOIN Post.EnclosureMedia as Enclosure
				WHERE 0=0
				AND Post.PostId = ");
			cfqueryparam(value=arguments.postId);
			writeOutput(" AND Enclosure.MediaUrl = ");
			cfqueryparam(value=arguments.mediaUrl);
			writeOutput(" AND Enclosure.MediaId <> '' ");
		}
		if (arrayLen(Data)) {
			mediaId = Data[1]["MediaId"];
		} else {
			mediaId = 0;
		}
		// Return it
		return mediaId;
	}

	public numeric function getPageCollectionEnclosureMediaIdByUrl(required numeric pageCollectionId, required string mediaUrl) output="false" hint="Same as getPostEnclosureMediaIdByUrl, but for a Page Collection's hero enclosure instead of a Post's." {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Enclosure.MediaId as MediaId,
				Enclosure.MediaUrl as MediaUrl
				)
				FROM PageCollection as PageCollection
				LEFT JOIN PageCollection.EnclosureMedia as Enclosure
				WHERE 0=0
				AND PageCollection.PageCollectionId = ");
			cfqueryparam(value=arguments.pageCollectionId);
			writeOutput(" AND Enclosure.MediaUrl = ");
			cfqueryparam(value=arguments.mediaUrl);
			writeOutput(" AND Enclosure.MediaId <> '' ");
		}
		if (arrayLen(Data)) {
			mediaId = Data[1]["MediaId"];
		} else {
			mediaId = 0;
		}
		return mediaId;
	}

	public numeric function getEnclosureMediaIdByPostId(required numeric postId) output="false" hint="This returns the mediaId of the post enclosure" {
		// Get the current enclosure for this post
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map ( ");
			writeOutput(" Enclosure.MediaId as MediaId
				)
				FROM Post as Post ");
			writeOutput(" LEFT JOIN Post.EnclosureMedia as Enclosure
				WHERE 0=0
				AND Post.PostId = ");
			cfqueryparam(value=arguments.postId);
			writeOutput(" AND Enclosure.MediaId <> '' ");
		}
		if (arrayLen(Data)) {
			mediaId = Data[1]["MediaId"];
		} else {
			mediaId = 0;
		}
		// Return it
		return mediaId;
	}

	public string function getMediaUrlByMediaId(required numeric mediaId) output="false" hint="Extract the media URL for a given mediaId" {
		param name="local.mediaUrl" default="";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				MediaUrl as MediaUrl,
				MediaThumbnailUrl as MediaThumbnailUrl
				)
				
				FROM Media
				WHERE MediaId = ");
			cfqueryparam(value=arguments.mediaId, cfsqltype="integer");
		}
		// Return it
		if (arrayLen(Data)) {
			mediaUrl = Data[1]["MediaUrl"];
		}
		return mediaUrl;
	}

	public string function getMediaIdByMediaUrl(required string mediaUrl) output="false" hint="Extract the mediaId by the media URL. This is used to determine if we have media in our system prior to playing it using the galaxiePlayer.cfm template. We need to make sure that we are only playing videos that we have in the media table, otherwise, bad actors can use the videoUrl to host bad stuff, like porn." {
		param name="local.mediaId" default="";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				MediaId as MediaId,
				MediaUrl as MediaUrl,
				MediaThumbnailUrl as MediaThumbnailUrl
				)
				FROM Media
				
				WHERE MediaUrl = ");
			cfqueryparam(value=arguments.mediaUrl, cfsqltype="integer");
		}
		// Return it
		if (arrayLen(Data)) {
			mediaId = Data[1]["MediaId"];
		}
		return mediaId;
	}

	public string function getEnclosureUrlFromMediaPath(required string mediaPath, boolean returnAbsolutePath="true" hint="If set to true, this only returns the absolute path minus the domain name (ie https://www.google.com)") output="false" hint="Helper function to extract the enclosures mediaUrl from the mediaPath." {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var enclosureUrl = "";
		param name="enclosureUrl" default="";
		// Note: the getFileFromPath is a native ColdFusion function.
		if (arguments.returnAbsolutePath) {
			enclosureUrl = application.baseUrl & "/assets/enclosures/" & getFileFromPath(arguments.mediaPath);
		} else {
			enclosureUrl = application.baseUrl & "/assets/enclosures/" & arguments.mediaPath;
		}
		return enclosureUrl;
	}

	public array function getPostMedia(required string postId) output="false" hint="Gets all of the media for a given post. The other functions just return the enclosure record." {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map ( ");
			writeOutput(" PostAssets.MediaRef.MediaId as MediaId,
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
				AND Post.PostId = ");
			cfqueryparam(value=arguments.postId);
			writeOutput(" AND MediaId <> '' ");
		}
		return Data;
	}

	public string function insertMediaRecord(required string mediaPath, required string mediaUrl, string mediaThumbnailUrl="", required string mediaType, string mimeType="", boolean enclosure="false", string mediaTitle="", string mediaHeight="", string mediaWidth="", string mediaSize="", string providerVideoId="", any postId="", any commentId="", any pageCollectionId="") output="false" hint="Inserts a media database record after a file upload" {
		// Optional args
		// Mime types may not be available for external links
		// Media can be placed into either a comment or a post - or, for the same enclosure system reused on
		// a Page Collection's hero, a page collection. Mutually exclusive with postId.
		transaction {
			// Load the media type and media ORM database objects.
			if (len(arguments.mediaType)) {
				MediaTypeDbObj = entityLoad("MediaType", { MediaTypeStrId = arguments.mediaType }, "true" );
			}
			// Load the mime type
			if (len(arguments.mimeType)) {
				MimeTypeDbObj = entityLoad("MimeType", { MimeType = arguments.mimeType }, "true" );
			}
			// If this is an enclosure, load the post or page collection object
			if (arguments.enclosure and arguments.postId neq '') {
				PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
			} else if (arguments.enclosure and len(arguments.pageCollectionId)) {
				PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" );
			}
			// ************************* Save the data into the database *************************
			// Instantiate the media object
			MediaDbObj = entityNew("Media");
			if (arguments.mediaType neq "") {
				MediaDbObj.setMediaTypeRef(MediaTypeDbObj);
			}
			// The mime type may be coming in incorrectly and is not being properly loaded in the code above. Check on next version.
			if (len(arguments.mimeType) and isDefined("MimeTypeDbObj")) {
				MediaDbObj.setMimeTypeRef(MimeTypeDbObj);
			}
			MediaDbObj.setMediaTitle(arguments.mediaTitle);
			MediaDbObj.setMediaPath(arguments.mediaPath);
			// destination & UploadFileObj.serverFile
			MediaDbObj.setMediaUrl(arguments.mediaUrl);
			// imageUrl
			MediaDbObj.setMediaThumbnailUrl(arguments.mediaThumbnailUrl);
			// imageUrl
			MediaDbObj.setMediaHeight(arguments.mediaHeight);
			// imageInfo.height
			MediaDbObj.setMediaWidth(arguments.mediaWidth);
			// imageInfo.width
			MediaDbObj.setMediaSize(arguments.mediaSize);
			// UploadFileObj.filesize
			MediaDbObj.setProviderVideoId(arguments.providerVideoId);
			MediaDbObj.setDate(application.blog.blogNow());
			// Save the postId and commentId into the junction tables if they were supplied.
			// Save the postId into the junction table when updating a post.
			if (len(arguments.postId)) {
				// Load the post entity
				PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
				// If this is an enclosure, populate the enclosure column with the mediaId
				if (arguments.enclosure) {
					// Set the enclosureMedia column. Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef
					PostDbObj.setEnclosureMedia(MediaDbObj);
					// Last hero wins (applyLastHeroWins): a new picture or video takes the place of every other hero.
					variables.blog.posts.applyLastHeroWins(PostDbObj, "media");
				}
				// Create a new PostMedia entity
				PostMediaDbObj = entityNew("PostMedia");
				// Set data in the post media table
				PostMediaDbObj.setPostRef(PostDbObj);
				PostMediaDbObj.setMediaRef(MediaDbObj);
				PostMediaDbObj.setDate(application.blog.blogNow());
				// Save it
				EntitySave(PostMediaDbObj);
			}
			// Save the commentId into the junction table when updating a comment.
			if (len(arguments.commentId)) {
				// Load the comment entity
				CommentDbObj = entityLoad("Comment", { CommentId = arguments.commentId }, "true" );
				// Create a new CommentMedia entity
				CommentMediaDbObj = entityNew("CommentMedia");
				// Set data
				CommentMediaDbObj.setCommentRef(CommentDbObj);
				CommentMediaDbObj.setMediaRef(MediaDbObj);
				CommentMediaDbObj.setDate(application.blog.blogNow());
				// Save it
				EntitySave(CommentMediaDbObj);
			}
			// Set the enclosure directly on the page collection - no junction table needed, a hero is always
			// exactly one media/map/carousel (unlike Post's PostMedia, which tracks a whole gallery per post).
			if (len(arguments.pageCollectionId)) {
				PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" );
				if (arguments.enclosure) {
					PageCollectionDbObj.setEnclosureMedia(MediaDbObj);
					PageCollectionDbObj.setEnclosureMap(javaCast("null",""));
					PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""));
				}
				EntitySave(PageCollectionDbObj);
			}
			// Save the post object if the postId was sent in
			if (len(arguments.postId) gt 0) {
				EntitySave(PostDbObj);
			}
			// Save the media entity.
			EntitySave(MediaDbObj);
		}
		// And return the MediaId
		return MediaDbObj.getMediaId();
	}

	public string function updateMediaRecord(required string mediaId, string mediaPath="", string mediaUrl="", string mediaThumbnailUrl="", string mediaType="", string mimeType="", boolean enclosure="false", string mediaTitle="", string mediaWidth="", string mediaHeight="", string mediaSize="", string mediaVideoCoverUrl="", string mediaVideoVttFileUrl="", string providerVideoId="", any postId="", any commentId="", any pageCollectionId="") output="false" hint="Updates a media database record after a file upload or a url to an external image source has been provided." {
		// The mediaId argument is the only required argument. All other args are not required.
		// Non required args
		// Optional args
		// Video captions and cover
		// Media can be placed into either a comment or a post - or, for the same enclosure system reused on
		// a Page Collection's hero, a page collection. Mutually exclusive with postId.
		transaction {
			// Load the media type and media ORM database objects if the arguments are present.
			if (len(arguments.MediaType) gt 0) {
				MediaTypeObj = entityLoad("MediaType", { MediaTypeStrId = arguments.mediaType }, "true" );
			}
			// Load the mime type
			if (len(arguments.mimeType) gt 0) {
				MimeTypeDbObj = entityLoad("MimeType", { MimeType = arguments.mimeType }, "true" );
			}
			// If this is an enclosure, load the post or page collection object
			if (arguments.enclosure and arguments.postId neq '') {
				PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
			} else if (arguments.enclosure and len(arguments.pageCollectionId)) {
				PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" );
			}
			// ************************* Save the data into the database *************************
			// Instantiate the media object
			MediaDbObj = entityLoad("Media", { MediaId = arguments.mediaId }, "true" );
			if (len(arguments.MediaType) gt 0 and isDefined("MediaTypeObj")) {
				MediaDbObj.setMediaTypeRef(MediaTypeObj);
			}
			if (len(arguments.mimeType) gt 0 and isDefined("MimeTypeDbObj")) {
				MediaDbObj.setMimeTypeRef(MimeTypeDbObj);
			}
			if (len(arguments.mediaTitle) gt 0) {
				MediaDbObj.setMediaTitle(arguments.mediaTitle);
			}
			if (len(arguments.mediaPath) gt 0) {
				MediaDbObj.setMediaPath(arguments.mediaPath);
			}
			if (len(arguments.mediaUrl) gt 0) {
				MediaDbObj.setMediaUrl(arguments.mediaUrl);
			}
			if (len(arguments.mediaThumbnailUrl) gt 0) {
				MediaDbObj.setMediaThumbnailUrl(arguments.mediaThumbnailUrl);
			}
			if (len(arguments.mediaHeight) gt 0) {
				MediaDbObj.setMediaHeight(arguments.mediaHeight);
				// imageInfo.height
			}
			if (len(arguments.mediaWidth) gt 0) {
				MediaDbObj.setMediaWidth(arguments.mediaWidth);
				// imageInfo.width
			}
			if (len(arguments.mediaSize) gt 0) {
				MediaDbObj.setMediaSize(arguments.mediaSize);
				// UploadFileObj.filesize
			}
			// Video captions and image cover
			if (len(arguments.mediaVideoCoverUrl) gt 0) {
				MediaDbObj.setMediaVideoCoverUrl(arguments.mediaVideoCoverUrl);
			}
			if (len(arguments.mediaVideoVttFileUrl) gt 0) {
				MediaDbObj.setMediaVideoVttFileUrl(arguments.mediaVideoVttFileUrl);
			}
			if (len(arguments.providerVideoId) gt 0) {
				MediaDbObj.setProviderVideoId(arguments.providerVideoId);
			}
			MediaDbObj.setDate(application.blog.blogNow());
			// Save the postId and commentId into the junction tables if they were supplied.
			// Save the postId into the junction table when updating a post.
			if (arguments.enclosure and arguments.postId neq '') {
				// Load the post entity
				PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
				// If this is an enclosure, populate the enclosure column with the mediaId
				// Note: this is a psuedo name. The actual column is Post.EnclosureMediaRef
				PostDbObj.setEnclosureMedia(MediaDbObj);
				// Last hero wins (applyLastHeroWins): a new picture or video takes the place of every other hero.
				variables.blog.posts.applyLastHeroWins(PostDbObj, "media");
			}
			// Same enclosure handling for a page collection hero - no junction table, always exactly one.
			if (arguments.enclosure and len(arguments.pageCollectionId)) {
				PageCollectionDbObj.setEnclosureMedia(MediaDbObj);
				PageCollectionDbObj.setEnclosureMap(javaCast("null",""));
				PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""));
			}
			// Save the post object if this is an enclosure
			if (arguments.enclosure and arguments.postId neq '') {
				EntitySave(PostDbObj);
			}
			// Save the page collection object if this is an enclosure
			if (arguments.enclosure and len(arguments.pageCollectionId)) {
				EntitySave(PageCollectionDbObj);
			}
			// Save the media entity.
			EntitySave(MediaDbObj);
		}
		// And return the MediaId
		return MediaDbObj.getMediaId();
	}

	// ********************************************************************************************************
	// 	Media Helpers
	// *********************************************************************************************************

	public string function getMediaTypeByVideoProvider(required string provider hint="Either Vimeo or youTube.", string returnType="mediaTypeStrId" hint="mediaTypeStrId, mediaType") output="false" hint="Determines the media type record for a video provider (i.e. Vimeo or YouTube)" {
		// Translate the provider into the string we have in the MediaType table
		switch (arguments.provider) {
			case "youtube":
				mediaTypeStrId = "youTube";
				mediaTypeId = "Video - YouTube URL";
				break;
			case "vimeo":
				mediaTypeStrId = "vimeo";
				mediaTypeId = "Video - Vimeo URL";
				break;
		}
		// Return it
		switch (returnType) {
			case "mediaTypeStrId":
				return mediaTypeStrId;
				break;
			case "mediaType":
				return mediaType;
				break;
		}
	}

	string function getYouTubeVideoId(required any youTubeUrl="") hint="Function to get the YouTube ID. This should work for most URL's. Gregory Alexander modified an approach suggested by Ray Camden" {
		// Check to see if this is a short YouTube URL (http://youtu.be/f89niPP64Hg)
		if (listGetAt(arguments.youTubeUrl, 2, '/') eq 'youtu.be') {
			youTubeId = listLast(arguments.youTubeUrl, '/');
		} else {
			youTubeId = reReplaceNoCase(arguments.youTubeUrl, ".*?v=([a-z0-9\-_]+).*","\1");
		}
		return youTubeId;
	}

	string function getVimeoVideoId(required any vimeoUrl="") hint="Function to get the Vimeo ID. This should work for most URL's. This gets all of the numeric values in a string" {
		arrUrl = rematch("[\d]+",arguments.vimeoUrl);
		return arrUrl[1];
	}

	// ********************************************************************************************************
	// 	Map functions
	// *********************************************************************************************************

	public string function getMapProviderIdByProviderStr(required string provider hint="Either Vimeo or youTube.") output="false" hint="Determines the MapProviderId by a provider (i.e. Bing or Google)" {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				MapProviderId
				)
				FROM MapProvider as MapProvider
				WHERE 0=0
				AND MapProvider.MapProvider = ");
			cfqueryparam(value=arguments.provider);
		}
		return Data[1]["MapProviderId"];
	}

	public array function getMapRoutesByMapId(required string mapId hint="Pass in the map id.") output="false" hint="Get's the routes for a given map id" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var MapDbObj = "";
		// Load the map entity. We need to do this as using a cfqueryparam does not work when using values for a primary or a foriegn key.
		MapDbObj = entityLoadByPK("Map", arguments.mapId);
		// Get the routes
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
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
				MapRoute.Longitude as Longitude, ");
			writeOutput(" '' as TopLeftLatitude,
				'' as TopLeftLongitude,
				'' as BottomRightLatitude,
				'' as BottomRightLongitude
				)
				FROM MapRoute as MapRoute
				WHERE
				MapRoute.MapRef = #MapDbObj.getMapId()# ");
		}
		return Data;
	}

	public any function getMapByMapId(required string mapId hint="Pass in the map id.") output="false" hint="Get's the map for a given map id" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		var MapArray = "";
		var MapDbObj = "";
		var MapStruct = "";
		var i = "";
		var mapRow = "";
		// Load the map entity. We need to do this as using a cfqueryparam does not work when using values for a primary or a foriegn key.
		MapDbObj = entityLoadByPK("Map", arguments.mapId);
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				Map.MapId as MapId,
				MapProviderRef.MapProvider as MapProvider, ");
			writeOutput(" 'satellite_road_labels' as MapType,
				PostRef.PostId as PostId,
				Map.HasMapRoutes as HasMapRoutes,
				Map.MapName as MapName,
				Map.MapTitle as MapTitle,
				Map.Location as Location,
				Map.GeoCoordinates as GeoCoordinates,
				Map.Latitude as Latitude,
				Map.Longitude as Longitude, ");
			writeOutput(" Map.TopLeftLatitude as TopLeftLatitude,
				Map.TopLeftLongitude as TopLeftLongitude,
				Map.BottomRightLatitude as BottomRightLatitude,
				Map.BottomRightLongitude as BottomRightLongitude, ");
			writeOutput(" Map.Zoom as Zoom,
				Map.OutlineMap as OutlineMap,
				Map.CustomMarkerUrl as CustomMarkerUrl
				)
				FROM Map as Map
				WHERE 0=0
				AND Map.MapId = #MapDbObj.getMapId()# ");
		}
		// **********************************************************************************************
		// 	Create the MapStruct structure. This logic is similiar to the getPost function that returns an array of structures
		// *************************************************************************************************
		// Create the array that we will place the structure into.
		MapArray = arrayNew(1);
		// Create our final structure
		if (arrayLen(Data)) {
			// Loop through the data to set the vars.
			cfloop(from="1", to=arrayLen(Data), index="i") {
				// Create a new struct
				MapStruct = structNew();
				// Set the values in the structure.
				mapRow = Data[i];
				MapStruct["MapId"] = Data[i]["MapId"];
				MapStruct["MapProvider"] = Data[i]["MapProvider"];
				MapStruct["MapType"] = Data[i]["MapType"];
				MapStruct["PostId"] = Data[i]["PostId"];
				MapStruct["HasMapRoutes"] = Data[i]["HasMapRoutes"];
				MapStruct["MapName"] = Data[i]["MapName"];
				MapStruct["MapTitle"] = Data[i]["MapTitle"];
				MapStruct["Location"] = Data[i]["Location"];
				MapStruct["GeoCoordinates"] = Data[i]["GeoCoordinates"];
				// I did not store the latitude and longitude separately with Bing Maps as all it needed was a comma separated value that I stored in the GeoCoordinates column. However, Azure Maps does not always use the same geo coordinate strucuture, sometimes it wants 'longitude,latidude' and other cases uses 'latitude,longitude' so I am storing both in the database to make it easier to understand what is going on. If the latitude and longitude is not defined, get the values from the geo coordinates which is always stored as latitude, longitude.
				if (structKeyExists(mapRow, "Latitude")) {
					MapStruct["Latitude"] = Data[i]["Latitude"];
				} else {
					// The GeoCoordinates will be blank with map routes. Also guard against a GeoCoordinates value that's non-empty but doesn't actually have a first comma-separated part (eg. malformed/incomplete data) - len() alone doesn't catch that and listGetAt() throws if the position isn't there.
					if (listLen(Data[i]["GeoCoordinates"]) gte 1) {
						MapStruct["Latitude"] = listGetAt(Data[i]["GeoCoordinates"],1);
					} else {
						MapStruct["Latitude"] = "";
					}
				}
				if (structKeyExists(mapRow, "Longitude")) {
					MapStruct["Longitude"] = Data[i]["Longitude"];
				} else {
					// The GeoCoordinates will be blank with map routes. Also guard against a GeoCoordinates value with no second comma-separated part (eg. malformed/incomplete data) - len() alone doesn't catch that and listGetAt() throws if the position isn't there.
					if (listLen(Data[i]["GeoCoordinates"]) gte 2) {
						MapStruct["Longitude"] = listGetAt(Data[i]["GeoCoordinates"],2);
					} else {
						MapStruct["Longitude"] = "";
					}
				}
				// The following columns may be null and I need to replace the null with empty strings. I introduced them with version 4
				if (structKeyExists(mapRow, "TopLeftLatitude")) {
					MapStruct["TopLeftLatitude"] = Data[i]["TopLeftLatitude"];
				} else {
					MapStruct["TopLeftLatitude"] = "";
				}
				if (structKeyExists(mapRow, "TopLeftLongitude")) {
					MapStruct["TopLeftLongitude"] = Data[i]["TopLeftLongitude"];
				} else {
					MapStruct["TopLeftLongitude"] = "";
				}
				if (structKeyExists(mapRow, "BottomRightLatitude")) {
					MapStruct["BottomRightLatitude"] = Data[i]["BottomRightLatitude"];
				} else {
					MapStruct["BottomRightLatitude"] = "";
				}
				if (structKeyExists(mapRow, "BottomRightLongitude")) {
					MapStruct["BottomRightLongitude"] = Data[i]["BottomRightLongitude"];
				} else {
					MapStruct["BottomRightLongitude"] = "";
				}
				// User defined properties
				MapStruct["Zoom"] = Data[i]["Zoom"];
				MapStruct["OutlineMap"] = Data[i]["OutlineMap"];
				MapStruct["CustomMarkerUrl"] = Data[i]["CustomMarkerUrl"];
				// Append the final structure inside of an array.
				arrayAppend(MapArray, MapStruct);
			}
			// cfloop from="1" to="#arrayLen(Data)#" index="i"
		}
		// cfif arrayLen(Data)
		return MapArray;
	}

	public string function saveMap(string postId="" hint="Pass in the postId - mutually exclusive with pageCollectionId", string pageCollectionId="" hint="Pass in the pageCollectionId when this map is a Page Collection's hero enclosure instead of a Post's", string mapId="" hint="Pass in the mapId if present", string mapName="" hint="Not used in this version", string provider="Azure Maps" hint="Pass in the provider (Bing Maps is retired on June 2025).", required string mapAddress="" hint="Pass in the location or address", required string mapCoordinates="" hint="Pass in latitude and longitude separated by a comma", required string latitude="" hint="Pass in latitude. Use with Azure maps", required string longitude="" hint="Pass in the longitude. Used with Azure maps", string mapType="" hint="Pass in the mapType", string mapZoom="" hint="Pass in zoom level. It is a number between 1 and 19", string isEnclosure="" hint="We need to know if this map will be used for an enclosure or in the post body.", boolean outlineMap="false" hint="This is a boolean value", string customMarker="" hint="Pass in the URL of your custom marker, if any") output="false" hint="Saves a map into the database" {
		// Optional args
		transaction {
			// Get the provider. We are using Azure Maps right now
			ProviderDbObj = entityLoad("MapProvider", { MapProvider = 'Azure Maps' }, "true" );
			// And the map type. Our default is aerial
			// MapType.MapProviderRef is a plain int column, not a relation, so filter on the provider's id. Passing the entity itself throws a ClassCastException.
			MapTypeDbObj = entityLoad("MapType", { MapType = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" );
			if (arguments.mapId neq '') {
				// Load the Map entity
				MapDbObj = entityLoadByPK("Map", arguments.mapId);
			} else {
				// Create a new Map entity
				MapDbObj = entityNew("Map");
			}
			// Set the values
			MapDbObj.setMapProviderRef(ProviderDbObj);
			MapDbObj.setMapTypeRef(MapTypeDbObj);
			MapDbObj.setMapName(arguments.mapName);
			MapDbObj.setZoom(arguments.mapZoom);
			MapDbObj.setLocation(arguments.mapAddress);
			MapDbObj.setGeoCoordinates(arguments.mapCoordinates);
			MapDbObj.setLatitude(arguments.latitude);
			MapDbObj.setLongitude(arguments.longitude);
			MapDbObj.setCustomMarkerUrl(arguments.customMarker);
			MapDbObj.setOutlineMap(arguments.outlineMap);
			// Note: for routes, we don't  need the geocoordinates on the map
			MapDbObj.setDate(application.blog.blogNow());
			// Finally, save the MapId into the post table.
			if (arguments.postId neq '') {
				// Load the post entity
				PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
				// Save the PostRef
				MapDbObj.setPostRef(PostDbObj);
				// If this is an enclosure, remove the media enclosure and set the new map encosure with the map id
				if (arguments.isEnclosure) {
					// Set the enclosureMap. The actual column is Post.EnclosureMapRef.
					PostDbObj.setEnclosureMap(MapDbObj);
					// Last hero wins (applyLastHeroWins): a map takes the place of every other hero.
					variables.blog.posts.applyLastHeroWins(PostDbObj, "map");
					// Save it
					EntitySave(PostDbObj);
				}
			} else if (len(arguments.pageCollectionId)) {
				// Same handling for a page collection hero.
				PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" );
				MapDbObj.setPageCollectionRef(PageCollectionDbObj);
				if (arguments.isEnclosure) {
					PageCollectionDbObj.setEnclosureMap(MapDbObj);
					PageCollectionDbObj.setEnclosureMedia(javaCast("null",""));
					PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""));
					EntitySave(PageCollectionDbObj);
				}
			}
			// Save the map.
			EntitySave(MapDbObj);
		}
		// Return the mapId
		return MapDbObj.getMapId();
	}

	public string function saveMapRoute(string mapId="" hint="Pass in the mapId if present", string mapRouteId="" hint="Pass in the mapRouteId if present", string postId="" hint="Pass in the postId - mutually exclusive with pageCollectionId", string pageCollectionId="" hint="Pass in the pageCollectionId when this map route is a Page Collection's hero enclosure instead of a Post's", required string provider="Azure Maps" hint="Pass in the provider", required boolean isEnclosure="true" hint="We need to determine if this is an enclosure in order to create the proper relationships in the database.", string locationGeoCoordinates="" hint="Pass in the address, and latitude and longitude separated by a comma. The locationGeoCoordinates should be a CF list object. The data should be formatted like so: address_geoCoordinates_address1_geoCoordinates1_address2_geoCoordinates2_ etc", string mapType="" hint="Pass in the map type (i.e. 'road'", string mapZoom="" hint="Pass in selected zoom") output="false" hint="Saves a map into the database" {
		transaction {
			// Get the provider. We are using Azure Maps right now
			ProviderDbObj = entityLoad("MapProvider", { MapProvider = 'Azure Maps' }, "true" );
			// And the map type. This used to be a hard-coded entityLoadByPK("MapType", 11) ("our default is
			// satellite_road_labels") - but MapType ids differ between installs, and on galaxieblog.org there is no id 11, so
			// the lookup returned null and every route save failed with "variable [MAPTYPEDBOBJ] doesn't exist" (Lucee
			// drops a variable set to null). Look it up the same way saveMap() does - by the style the map was saved with
			// and the provider - then fall back to id 11, then to any type for this provider.
			MapTypeDbObj = "";
			if (len(arguments.mapType) and isObject(ProviderDbObj)) {
				MapTypeDbObj = entityLoad("MapType", { MapType = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" );
			}
			if (isNull(MapTypeDbObj) or not isObject(MapTypeDbObj)) {
				MapTypeDbObj = entityLoadByPK("MapType", 11 );
			}
			if ((isNull(MapTypeDbObj) or not isObject(MapTypeDbObj)) and isObject(ProviderDbObj)) {
				providerMapTypes = entityLoad("MapType", { MapProviderRef = ProviderDbObj.getMapProviderId() });
				if (arrayLen(providerMapTypes)) {
					MapTypeDbObj = providerMapTypes[1];
				}
			}
			if (arguments.mapId neq '') {
				// Load the Map entity
				MapDbObj = entityLoadByPK("Map", arguments.mapId);
				// Load the MapRoute entity
				MapRouteDbObj = entityLoad("MapRoute", { MapRef = MapDbObj }, "false" );
				// And delete the map route records. According to my limited testing, is probably the most efficient way to delete bulk records.
				cfquery(name="deleteMapRoutes", dbtype="hql") {
					writeOutput(" DELETE MapRoute
						WHERE MapRef = #MapDbObj.getMapId()# ");
				}
			} else {
				// Create a new Map entity
				MapDbObj = entityNew("Map");
			}
			// Set the values
			MapDbObj.setMapProviderRef(ProviderDbObj);
			// Only when a type was found above - a route still saves and draws without one.
			if (not isNull(MapTypeDbObj) and isObject(MapTypeDbObj)) {
				MapDbObj.setMapTypeRef(MapTypeDbObj);
			}
			MapDbObj.setHasMapRoutes(true);
			// location is derived from the map coordinate string
			// Note: for routes, we don't need the geocoordinates on the map
			MapDbObj.setDate(application.blog.blogNow());
			// Save the the routes into the database
			// Loop through our custom location geo coordinate object that was sent
			cfloop(from="1", to=listLen(arguments.locationGeoCoordinates, ':'), index="i") {
				// Extract the data from the list.
				geoLocObject = listGetAt(arguments.locationGeoCoordinates, i, ':');
				routeLocation = listGetAt(geoLocObject, 1, '_');
				routeLatitude = listGetAt(geoLocObject, 2, '_');
				routeLongitude = listGetAt(geoLocObject, 3, '_');
				// cfoutput#routeLocation#<br/>cfoutput
				// If this is an enclosure, delete any previous map routes
				transaction {
					MapRouteDbObj = entityNew("MapRoute");
					// Debugging:
					// i:#i# locObject: #locObject# location: #location# latitude: #latitude# longitude: #longitude#<br/>
					// Set the values
					MapRouteDbObj.setMapRef(MapDbObj);
					// Loop through the location geocoordinate list that was sent in.
					MapRouteDbObj.setLocation(routeLocation);
					MapRouteDbObj.setGeoCoordinates(routeLatitude & ',' & routeLongitude);
					// Set the latitude and longitude for Azure Maps.
					MapRouteDbObj.setLatitude(routeLatitude);
					MapRouteDbObj.setLongitude(routeLongitude);
					MapRouteDbObj.setDate(application.blog.blogNow());
					// Save it
					EntitySave(MapRouteDbObj);
				}
			}
			// The route changed, so drop its cached thumbnail. Renderer rebuilds it on the next view.
			try {
				staleThumbnailFolder = expandPath(application.baseUrl & "/assets/enclosures/thumbnails/maps");
				if (directoryExists(staleThumbnailFolder)) {
					cfdirectory(action="list", directory=staleThumbnailFolder, filter="map-#MapDbObj.getMapId()#*.png", name="staleThumbnails");
					cfloop(query="staleThumbnails") {
						cffile(action="delete", file="#staleThumbnailFolder#/#staleThumbnails.name#");
					}
				}
			} catch (any cfcatch) {
			}
			// Finally, save the MapId into the post table.
			if (arguments.postId neq '') {
				// Load the post entity
				PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );
				// Save the PostRef
				MapDbObj.setPostRef(PostDbObj);
				// If this is an enclosure, remove the media enclosure and set the new map encosure with the map id
				if (arguments.isEnclosure) {
					// Set the enclosureMap. The actual column is Post.EnclosureMapRef
					PostDbObj.setEnclosureMap(MapDbObj);
					// Last hero wins (applyLastHeroWins): a map takes the place of every other hero.
					variables.blog.posts.applyLastHeroWins(PostDbObj, "map");
				}
				EntitySave(PostDbObj);
			} else if (len(arguments.pageCollectionId)) {
				// Same handling for a page collection hero.
				PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" );
				MapDbObj.setPageCollectionRef(PageCollectionDbObj);
				if (arguments.isEnclosure) {
					PageCollectionDbObj.setEnclosureMap(MapDbObj);
					PageCollectionDbObj.setEnclosureMedia(javaCast("null",""));
					PageCollectionDbObj.setEnclosureCarousel(javaCast("null",""));
				}
				EntitySave(PageCollectionDbObj);
			}
			// Save the map.
			EntitySave(MapDbObj);
		}
		// Return the mapId
		return MapDbObj.getMapId();
	}

	// ****************************************************************************************************
	// 	Carousel functions
	// ******************************************************************************************************

	public any function getCarousel(required any carouselId, string itemIdList="" hint="Optional, comma-separated CarouselItemIds - when non-empty, only those items are returned (in the given order isn't guaranteed by SQL, callers that care re-sort client side). Added for the hero image pool feature, which shows a deterministic subset of a shared pool carousel rather than every item in it - every existing caller passes nothing and is unaffected.") output="false" hint="Returns the carousel data for a given post" {
		// Local to this function. These were in the component's variables scope, which every request shares, and two visitors at the same time overwrote each other's values.
		var Data = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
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
				WHERE Carousel.CarouselId = ");
			cfqueryparam(value=arguments.carouselId, cfsqltype="cf_sql_integer");
			if (len(arguments.itemIdList)) {
				writeOutput(" AND CarouselItem.CarouselItemId IN ( ");
				cfqueryparam(value=arguments.itemIdList, cfsqltype="cf_sql_integer", list="true");
				writeOutput(" ) ");
			}
			writeOutput(" ORDER BY CarouselItem.CarouselItemId ");
		}
		// Return the array.
		return Data;
	}

	public string function getHeroImagePoolCarouselId() output="false" hint="The blog-wide hero image pool's CarouselId (BlogOption.HeroImagePoolCarouselRef), or '' if no pool has been created yet - the admin UI creates it lazily on first use, so a fresh blog legitimately has none." {
		var Data = "";
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map (
				BlogOption.HeroImagePoolCarouselRef.CarouselId as CarouselId
				)
				FROM
				BlogOption as BlogOption
				WHERE BlogOption.BlogOptionId = 1 ");
		}
		if (arrayLen(Data) and len(Data[1]["CarouselId"])) {
			return Data[1]["CarouselId"];
		} else {
			return "";
		}
	}
}
