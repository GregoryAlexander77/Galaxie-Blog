component displayName="Media" output="true" hint="Media, enclosures, videos, maps and carousels. Split out of Galaxie.cfc (2026-11-22); reached as application.blog.media." {
	// What every service shares (galaxieServiceShared.cfm, 2026-12-09: included instead of extending a base component, which made
	// every call with named arguments slow on Adobe ColdFusion).
	include "galaxieServiceShared.cfm";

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
			writeOutput(" AND Enclosure.MediaId #application.sqlNotBlank# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
			writeOutput(" AND Enclosure.MediaId #application.sqlNotBlank# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
			writeOutput(" AND Enclosure.MediaId #application.sqlNotBlank# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
			enclosureUrl = application.baseUrl & "/enclosures/" & getFileFromPath(arguments.mediaPath);
		} else {
			enclosureUrl = application.baseUrl & "/enclosures/" & arguments.mediaPath;
		}
		return enclosureUrl;
	}

	public array function getPostMedia(required string postId) output="false" hint="Gets all of the media for a given post. The other functions just return the enclosure record." {
		cfquery(name="Data", dbtype="hql") {
			writeOutput(" SELECT new Map ( ");
			writeOutput(" PostAssets.MediaRef.MediaId as MediaId,
				PostAssets.MediaRef.MediaTypeRef.MediaTypeName as MediaType,
				PostAssets.MediaRef.MimeTypeRef.MimeTypeName as MimeType,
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
			writeOutput(" AND MediaId #application.sqlNotBlank# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
				MimeTypeDbObj = entityLoad("MimeType", { MimeTypeName = arguments.mimeType }, "true" );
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
					// Last hero wins, as on a post (2026-12-09, Heroes.cfc): the picture or video takes the place of every other hero.
					variables.blog.heroes.applyLastHeroWins(PageCollectionDbObj, "media", "pageCollection");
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
				MimeTypeDbObj = entityLoad("MimeType", { MimeTypeName = arguments.mimeType }, "true" );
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
				// Last hero wins, as on a post (2026-12-09, Heroes.cfc): the picture or video takes the place of every other hero.
				variables.blog.heroes.applyLastHeroWins(PageCollectionDbObj, "media", "pageCollection");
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
				AND MapProvider.MapProviderName = ");
			cfqueryparam(value=arguments.provider);
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
				MapRoute.MapRef.MapProviderRef.MapProviderName as MapProvider,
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
				MapRoute.MapRef.MapId = #MapDbObj.getMapId()#
				ORDER BY MapRoute.MapRouteId "); // the order they were saved in, which is the order of the trip
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
				Map.MapProviderRef.MapProviderName as MapProvider, ");
			writeOutput(" 'satellite_road_labels' as MapType,
				Post.PostId as PostId,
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
				LEFT JOIN Map.PostRef as Post
				WHERE 0=0
				AND Map.MapId = #MapDbObj.getMapId()# ");
		}
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
				// A scene's map, and a Page Collection's, has no post. Those weren't found at all until the join above was a left one (2026-12-25).
				MapStruct["PostId"] = mapRow["PostId"] ?: "";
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
			ProviderDbObj = entityLoad("MapProvider", { MapProviderName = 'Azure Maps' }, "true" );
			// And the map type. Our default is aerial
			// MapType.MapProviderRef is a plain int column, not a relation, so filter on the provider's id. Passing the entity itself throws a ClassCastException.
			MapTypeDbObj = entityLoad("MapType", { MapTypeName = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" );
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
					// Last hero wins, as on a post (2026-12-09, Heroes.cfc): a map takes the place of every other hero.
					variables.blog.heroes.applyLastHeroWins(PageCollectionDbObj, "map", "pageCollection");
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
			ProviderDbObj = entityLoad("MapProvider", { MapProviderName = 'Azure Maps' }, "true" );
			// And the map type. This used to be a hard-coded entityLoadByPK("MapType", 11) ("our default is
			// satellite_road_labels") - but MapType ids differ between installs, and on galaxieblog.org there is no id 11, so
			// the lookup returned null and every route save failed with "variable [MAPTYPEDBOBJ] doesn't exist" (Lucee
			// drops a variable set to null). Look it up the same way saveMap() does - by the style the map was saved with
			// and the provider - then fall back to id 11, then to any type for this provider.
			MapTypeDbObj = "";
			if (len(arguments.mapType) and isObject(ProviderDbObj)) {
				MapTypeDbObj = entityLoad("MapType", { MapTypeName = arguments.mapType, MapProviderRef = ProviderDbObj.getMapProviderId() }, "true" );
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
				// The stops it has, in the order of the trip: they get the new stops' values below, and only those left over are deleted
				// (2026-12-27). They were all deleted and made again, and SQLite gives a new row the id of a deleted one, which the ORM
				// session still held ("A different object with the same identifier value"): a saved route or journey couldn't be changed.
				local.keptStops = entityLoad("MapRoute", { MapRef = MapDbObj }, "MapRouteId asc");
			} else {
				// Create a new Map entity
				MapDbObj = entityNew("Map");
				local.keptStops = [];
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
				transaction {
					MapRouteDbObj = i lte arrayLen(local.keptStops) ? local.keptStops[i] : entityNew("MapRoute");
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
			// Stops the trip had and doesn't have now.
			for (local.left = listLen(arguments.locationGeoCoordinates, ':') + 1; local.left lte arrayLen(local.keptStops); local.left++) {
				cfquery(name="local.deleteMapRoute", dbtype="hql") {
					writeOutput(" DELETE FROM MapRoute as MapRoute WHERE MapRoute.MapRouteId = ");
					cfqueryparam(value=local.keptStops[local.left].getMapRouteId(), cfsqltype="cf_sql_integer");
				}
			}
			// A journey kept with this map (2026-12-25) shows only while its stops are the map's: its card is worked out again.
			variables.blog.journeys.forgetCover(MapDbObj.getMapId());
			// The route changed, so drop its cached thumbnail. Renderer rebuilds it on the next view.
			try {
				staleThumbnailFolder = expandPath(application.baseUrl & "/enclosures/thumbnails/maps");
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
					// Last hero wins, as on a post (2026-12-09, Heroes.cfc): a map takes the place of every other hero.
					variables.blog.heroes.applyLastHeroWins(PageCollectionDbObj, "map", "pageCollection");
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
				Font.FontName as Font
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
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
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
		if (application.oracleEmptyText ?: false) { Data = application.emptyTextObj.fix(Data); }
		if (arrayLen(Data) and len(Data[1]["CarouselId"])) {
			return Data[1]["CarouselId"];
		} else {
			return "";
		}
	}

	// ********************************************************************************************
	//	Pictures (2026-12-09): one picture from a file on the server, for the browser's uploads (api/Media.cfc uploadImage) and the API
	// ********************************************************************************************

	public struct function getAcceptedImageTypes() output="false" hint="The kinds of picture that may be uploaded, by mime type." {
		return {
			"image/jpeg": { extension: "jpg" },
			"image/gif": { extension: "gif" },
			"image/webp": { extension: "webp" },
			"image/png": { extension: "png" }
		};
	}

	public numeric function getImageMaxFileSize() output="false" hint="The largest picture that may be uploaded, in bytes (25 MB)." {
		/* Generous headroom for a high-resolution source photo (well past the 1920x1440 master resolution these get cropped down to),
		while still ruling out a huge uncompressed file by mistake. The CF Administrator's "Maximum size of post data" is the real first
		line of defense against a truly enormous request. */
		return 25 * 1024 * 1024;
	}

	public struct function saveImage(
		required struct actor hint="Who is uploading (see galaxieServiceShared.cfm).",
		required string sourcePath hint="The picture, in a temporary folder. It is moved to the blog's folder for this kind of picture.",
		string mediaProcessType="enclosure" hint="What the picture is for: enclosure, post, gallery, carousel, comment, heroCoverImage, pageCollectionHero, profilePicture, mediaVideoCoverUrl, a theme picture (blogBackgroundImage, logoImage...) and so on. It decides the folder and the extra copies.",
		string mediaTitle="",
		string mediaType="image",
		any postId="",
		any commentId="",
		any themeId="",
		any userId="",
		any pageCollectionId="",
		string quality="" hint="The compression for jpg and webp copies; blank for the blog's default.",
		string webpCopy="" hint="The WebP copy the browser made, in a temporary folder, or blank.",
		string cardCopy="" hint="The card copy the browser made (ColdFusion 2023 can't write WebP), or blank.",
		boolean makeWebp=false hint="Make the WebP copy here (the browser couldn't)."
	) output="false" hint="Saves one uploaded picture: the thumbnail, card and share copies, the WebP copy, then the database (a theme setting, a profile picture, a hero, or a Media row). Returns { error, errorMessage, location, mediaId, mediaActions }. The file isn't checked here for being a picture: the caller has done that (cffile accept and strict, or checkImageFile)." {

		var ImageObj = createObject("component", application.imageComponentPath);
		var StringUtilsObj = createObject("component", application.stringUtilsComponentPath);
		var Renderer = createObject("component", application.rendererComponentPath);
		var result = { "error": false, "errorMessage": "", "location": "", "mediaId": "", "mediaActions": "" };
		var resolvedImageQuality = len(trim(arguments.quality)) ? val(arguments.quality) : application.BlogOptionDbObj.getDefaultImageQuality();
		var processType = arguments.mediaProcessType;
		var sourceDirectory = getDirectoryFromPath(arguments.sourcePath);
		var serverFile = getFileFromPath(arguments.sourcePath);
		var fileSize = getFileInfo(arguments.sourcePath).size;
		var destination = "";
		var imageExists = false;
		var shownFile = serverFile;
		var shownSize = fileSize;
		var pictureBaseName = reReplace(serverFile, "\.[^.]+$", "");
		var webpFile = arguments.webpCopy;
		var webpTaken = false;
		var createThumbnail = false;
		var imageInfo = {};
		var mimeType = "";
		var imageUrl = "";
		var imageThumbnailUrl = "";
		var mediaActions = "";
		var mediaId = "";
		var facebookOptimized = false;
		var twitterOptimized = false;
		var googleOptimized = false;
		var posterCropsSafe = false;
		var socialMediaImagePath = "";
		var shareCrop = "";
		var shownDimensions = {};
		var saveThemeArgs = {};
		var mediaRecordArgs = {};

		if (processType eq "profilePicture") {
			// Everyone their own; someone else's with Manage Users.
			if ((arguments.actor.kind ?: "") neq "browser" or not variables.blog.users.mayChangePicture(arguments.userId)) {
				throw(type="Galaxie.NotAllowed", message="You can change only your own picture. Someone else's needs Manage Users.");
			}
		} else if (not variables.blog.users.mayAddMedia(arguments.actor, arguments)) {
			requireCapability(arguments.actor, "AssetEditor,EditComment,EditPost,ReleasePost");
		}

		// Reject an oversized picture before any copies are made.
		if (fileSize gt getImageMaxFileSize()) {
			try {
				fileDelete(arguments.sourcePath);
			} catch (any cfcatch) {
			}
			result.error = true;
			result.errorMessage = "<li>Image is too large (" & numberFormat(fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is " & (getImageMaxFileSize() / 1024 / 1024) & "MB.</li>";
			return result;
		}

		// Each kind of picture has its own folder, so names don't clash.
		destination = ImageObj.getImageUploadDestination(processType);
		if (processType eq "profilePicture") {
			// Everyone can upload one (2026-12-16): only a picture's own extension, and never over a picture that is already there.
			if (not listFindNoCase("jpg,jpeg,png,gif,webp", listLast(serverFile, "."))) {
				try {
					fileDelete(arguments.sourcePath);
				} catch (any cfcatch) {
				}
				result.error = true;
				result.errorMessage = "<li>A profile picture has to be a jpg, png, gif or webp file.</li>";
				return result;
			}
			pictureBaseName = left(reReplace(pictureBaseName, "[^A-Za-z0-9_-]+", "-", "all"), 80);
			if (fileExists(destination & "/" & pictureBaseName & "." & listLast(serverFile, ".")) or fileExists(destination & "/" & pictureBaseName & ".webp")) {
				pictureBaseName = pictureBaseName & "-" & lCase(left(replace(createUUID(), "-", "", "all"), 12));
			}
			serverFile = pictureBaseName & "." & lCase(listLast(serverFile, "."));
			if (compare(serverFile, getFileFromPath(arguments.sourcePath)) neq 0) {
				fileMove(arguments.sourcePath, sourceDirectory & "/" & serverFile);
			}
			shownFile = serverFile;
		}
		imageExists = fileExists(destination & serverFile);
		// A WebP with this name that belongs to another picture (photo.png, and now a new photo.jpg) is never replaced.
		webpTaken = fileExists(destination & "/" & pictureBaseName & ".webp") and not fileExists(destination & "/" & serverFile);

		// The thumbnail (for the administrative site), for enclosures, carousels, galleries and page collection heroes. Not for small pictures such as logos.
		createThumbnail = listFindNoCase("enclosure,carousel,gallery,pageCollectionHero", processType) gt 0;
		if (createThumbnail) {
			ImageObj.createThumbnail(sourceDirectory & "/" & serverFile, serverFile);
			mediaActions = listAppend(mediaActions, "Thumbnail Image");
		}
		/* The card-sized copy for the home page and the other card lists (2026-10-31): a post's picture, a hero cover image or a page
		collection's picture. */
		if (listFindNoCase("enclosure,heroCoverImage,pageCollectionHero", processType)) {
			if (len(ImageObj.createCardImage(sourceDirectory & "/" & serverFile))) {
				mediaActions = listAppend(mediaActions, "Card Image");
			}
			// ColdFusion 2023 and older can't write the card as WebP, so the browser made it (2026-12-03).
			if (not application.imageEngineSupportsWebP) {
				ImageObj.saveCardCopy(serverFile, arguments.cardCopy);
			}
		}

		// The size, read before the move (as the upload always did).
		cfimage(action="info", source=sourceDirectory & "/" & serverFile, structname="imageInfo");
		mimeType = fileGetMimeType(sourceDirectory & "/" & serverFile, true);

		cffile(action="move", source="#sourceDirectory#/#serverFile#", destination=destination, mode="644");

		imageUrl = application.baseUrl & imageFolderUrl(processType) & serverFile;
		if (createThumbnail) {
			if (processType contains "Background") {
				imageThumbnailUrl = application.baseUrl & "/images/background/thumbnails/" & serverFile;
			} else {
				imageThumbnailUrl = application.baseUrl & "/enclosures/thumbnails/" & serverFile;
			}
		}

		/* The share pictures, for a post's picture, a Hero Cover Image (seoMetaTags.cfm uses them for og:image) and a video's cover when
		the crop can't overwrite the cover itself. */
		posterCropsSafe = processType eq "mediaVideoCoverUrl"
			and ImageObj.getSocialMediaDestination(destination & "\" & serverFile, "facebook") neq destination & "\" & serverFile;
		if ((processType eq "enclosure" and arguments.mediaType eq "image") or processType eq "heroCoverImage" or posterCropsSafe) {
			try {
				socialMediaImagePath = destination & "\" & serverFile;
				ImageObj.createSocialMediaImages(socialMediaImagePath, "facebook", "", resolvedImageQuality);
				mediaActions = listAppend(mediaActions, "Facebook Sharing Image");
				facebookOptimized = true;
				ImageObj.createSocialMediaImages(socialMediaImagePath, "twitter", "", resolvedImageQuality);
				mediaActions = listAppend(mediaActions, "Twitter Sharing Image");
				twitterOptimized = true;
				ImageObj.createSocialMediaImages(socialMediaImagePath, "google", "google16_9Image", resolvedImageQuality);
				mediaActions = listAppend(mediaActions, "Google 16x9 Sharing Image");
				googleOptimized = true;
				ImageObj.createSocialMediaImages(socialMediaImagePath, "google", "google4_3Image", resolvedImageQuality);
				mediaActions = listAppend(mediaActions, "Google 4x3 Sharing Image");
				ImageObj.createSocialMediaImages(socialMediaImagePath, "google", "google1_1Image", resolvedImageQuality);
				mediaActions = listAppend(mediaActions, "Google 1x1 Sharing Image");
				// Pinterest only when the picture is at least 1000x1500; it answers false otherwise.
				shareCrop = ImageObj.createSocialMediaImages(socialMediaImagePath, "pinterest", "", resolvedImageQuality);
				if (isBoolean(shareCrop) and shareCrop) {
					mediaActions = listAppend(mediaActions, "Pinterest Sharing Image");
				}
				// The 1200x900 crop that seoMetaTags.cfm falls back on.
				shareCrop = ImageObj.createSocialMediaImages(socialMediaImagePath, "classic", "", resolvedImageQuality);
				if (isBoolean(shareCrop) and shareCrop) {
					mediaActions = listAppend(mediaActions, "Classic GalaxieBlog 1200x900 Crop");
				}
			} catch (any cfcatch) {
				result.errorMessage = "Error creating social media images";
			}
		}

		// The page shows the WebP copy (2026-12-03). The uploaded picture stays next to it: the share pictures, the card and the thumbnail were made from it, and emails use those.
		if (arguments.makeWebp and not len(webpFile) and not webpTaken and application.imageEngineSupportsWebP and application.serverSupportsWebP) {
			webpFile = ImageObj.createWebpCopy(destination & "/" & serverFile, resolvedImageQuality);
		}
		if (len(webpFile)) {
			if (webpTaken) {
				try {
					fileDelete(webpFile);
				} catch (any cfcatch) {
				}
			} else {
				try {
					cffile(action="move", source=webpFile, destination="#destination#/#pictureBaseName#.webp", mode="644", nameconflict="overwrite");
					shownFile = pictureBaseName & ".webp";
					shownSize = getFileInfo(destination & "/" & shownFile).size;
					imageUrl = reReplace(imageUrl, "[^/]+$", "") & shownFile;
					mimeType = "image/webp";
				} catch (any cfcatch) {
					// Keep the uploaded picture.
				}
			}
		}
		// A picture uploaded again under the same name can have a new size (Renderer.cfc getLocalImageSize remembers them).
		if (structKeyExists(application, "galaxieImageSizes")) {
			structDelete(application.galaxieImageSizes, imageUrl);
		}
		// The size of the picture the page shows. ColdFusion 2023 can't open a WebP; getLocalImageSize reads its first bytes.
		if (shownFile neq serverFile) {
			shownDimensions = Renderer.getLocalImageSize(imageUrl);
			if (isNumeric(shownDimensions.width)) {
				imageInfo.width = shownDimensions.width;
				imageInfo.height = shownDimensions.height;
			}
		}

		// The database: a theme picture, a video's cover, a profile picture, a page collection's or post's hero, or a Media row.
		if (processType contains "Background" or processType eq "footerImage"
				or listFindNoCase("logoImage,logoImageMobile,defaultLogoImageForSocialMediaShare", processType)) {
			// Theme pictures are stored from /images/ on, without the blog's base URL (as Theme Settings' own save does).
			saveThemeArgs["themeId"] = arguments.themeId;
			saveThemeArgs[processType] = StringUtilsObj.setThemeFilePath(imageUrl);
			variables.blog.themes.saveTheme(argumentCollection = saveThemeArgs);
		} else if (processType eq "mediaVideoCoverUrl") {
			mediaId = getEnclosureMediaIdByPostId(arguments.postId);
			mediaId = updateMediaRecord(mediaId = mediaId, mediaVideoCoverUrl = imageUrl);
		} else if (processType eq "profilePicture") {
			variables.blog.users.saveUserProfileImage(userId = arguments.userId, profilePicture = imageUrl);
		} else if (processType eq "pageCollectionHero") {
			variables.blog.pageCollections.savePageCollectionHeroImage(pageCollectionId = arguments.pageCollectionId, heroImageUrl = imageUrl);
		} else if (processType eq "heroCoverImage") {
			// A plain field on the post (2026-10-01), for a post with no media enclosure of its own; or on a Page Collection (2026-12-09,
			// the same cover for both: models/services/Heroes.cfc).
			variables.blog.heroes.saveCover(variables.blog.heroes.getOwner(len(arguments.pageCollectionId) ? "pageCollection" : "post", len(arguments.pageCollectionId) ? arguments.pageCollectionId : arguments.postId), imageUrl);
		} else {
			// One at a time, or the mediaId may be duplicated.
			lock type="exclusive" timeout="15" {
				// The optional arguments are only passed when they have a value.
				if (len(arguments.postId)) {
					mediaRecordArgs["postId"] = arguments.postId;
				}
				if (len(arguments.commentId)) {
					mediaRecordArgs["commentId"] = arguments.commentId;
				}
				if (len(arguments.pageCollectionId)) {
					mediaRecordArgs["pageCollectionId"] = arguments.pageCollectionId;
				}
				mediaRecordArgs["mediaPath"] = destination & "\" & shownFile;
				mediaRecordArgs["mediaUrl"] = imageUrl;
				mediaRecordArgs["MediaThumbnailUrl"] = imageThumbnailUrl;
				mediaRecordArgs["mediaTitle"] = arguments.mediaTitle;
				mediaRecordArgs["mediaType"] = arguments.mediaType;
				mediaRecordArgs["mimeType"] = mimeType;
				mediaRecordArgs["enclosure"] = processType eq "enclosure" ? "true" : "false";
				mediaRecordArgs["mediaHeight"] = imageInfo.height;
				mediaRecordArgs["mediaWidth"] = imageInfo.width;
				mediaRecordArgs["mediaSize"] = shownSize;
				mediaRecordArgs["facebookOptimized"] = facebookOptimized;
				mediaRecordArgs["twitterOptimized"] = twitterOptimized;
				mediaRecordArgs["googleOptimized"] = googleOptimized;
				if (imageExists) {
					mediaId = updateMediaRecord(argumentCollection = mediaRecordArgs);
				} else {
					mediaId = insertMediaRecord(argumentCollection = mediaRecordArgs);
				}
			}
			// Keep the page collection's HeroImageUrl (what the pages read) in step with its enclosure.
			if (len(arguments.pageCollectionId)) {
				variables.blog.pageCollections.savePageCollectionHeroImage(pageCollectionId = arguments.pageCollectionId, heroImageUrl = imageUrl);
			}
		}

		result.location = imageUrl;
		result.mediaId = mediaId;
		result.mediaActions = mediaActions;
		return result;
	}

	public string function imageFolderUrl(required string mediaProcessType) output="false" hint="The address of the folder for this kind of picture, after the blog's base URL, ending with a slash (eg. /enclosures/gallery/)." {
		var processType = arguments.mediaProcessType;
		if (processType eq "post") {
			return "/enclosures/post/";
		} else if (processType eq "gallery") {
			return "/enclosures/gallery/";
		} else if (processType eq "carousel") {
			return "/enclosures/carousel/";
		} else if (processType eq "headerBackgroundImage" or processType eq "menuBackgroundImage") {
			return "/images/header/";
		} else if (processType eq "headerBodyDividerImage") {
			return "/images/divider/";
		} else if (processType contains "Background") {
			return "/images/background/";
		} else if (processType contains "Logo" or processType eq "footerImage") {
			return "/images/logo/";
		} else if (processType eq "mediaVideoCoverUrl") {
			return "/enclosures/videos/";
		} else if (processType eq "heroCoverImage") {
			return "/enclosures/";
		} else if (processType eq "profilePicture" or processType eq "userBio") {
			return "/images/photo/";
		// Custom content types
		} else if (processType contains "header") {
			return "/images/header/";
		} else if (processType contains "window") {
			return "/images/windows/";
		} else if (processType contains "pod") {
			return "/images/pods/";
		} else if (processType contains "footer") {
			return "/images/footer/";
		}
		return "/enclosures/";
	}


	// ********************************************************************************************
	//	The picture library (2026-12-09): list, details, rename and delete, for the API's /media routes
	// ********************************************************************************************

	public struct function listMedia(
		numeric page=1,
		numeric pageSize=50,
		string search="" hint="Words in the title (alt text) or the file name.",
		string mediaType="" hint="image, video... (MediaType.MediaTypeStrId); blank for all."
	) output="false" hint="A page of the media library, newest first: { items, total, page, pageSize }." {

		var whereClause = "1 = 1";
		var params = {};
		var rows = [];
		var total = 0;
		var items = [];
		var row = "";
		var size = max(1, min(100, int(arguments.pageSize)));
		var pageNumber = max(1, int(arguments.page));

		if (len(trim(arguments.search))) {
			whereClause &= " AND (lower(m.MediaTitle) LIKE :search OR lower(m.MediaUrl) LIKE :search)";
			params.search = "%" & lCase(trim(arguments.search)) & "%";
		}
		if (len(trim(arguments.mediaType))) {
			whereClause &= " AND t.MediaTypeStrId = :mediaType";
			params.mediaType = trim(arguments.mediaType);
		}
		total = ormExecuteQuery("SELECT count(m.MediaId) FROM Media m LEFT JOIN m.MediaTypeRef t WHERE " & whereClause, params, true);
		rows = ormExecuteQuery("SELECT m FROM Media m LEFT JOIN m.MediaTypeRef t WHERE " & whereClause & " ORDER BY m.MediaId DESC", params, false, { maxresults: size, offset: (pageNumber - 1) * size });
		for (row in rows) {
			arrayAppend(items, mediaSummary(row));
		}
		return { "items": items, "total": total, "page": pageNumber, "pageSize": size };
	}

	public struct function getMediaItem(required numeric mediaId) output="false" hint="One media row as the API shows it, or an empty struct." {
		var media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		if (isNull(media)) {
			return {};
		}
		return mediaSummary(media);
	}

	public struct function mediaSummary(required any media) output="false" hint="A media row for the API: addresses are whole (with the site), sizes are numbers." {
		var mediaTypeRow = arguments.media.getMediaTypeRef();
		var mimeTypeRow = arguments.media.getMimeTypeRef();
		var mediaDate = arguments.media.getDate();
		return {
			"id": arguments.media.getMediaId(),
			"url": wholeAddress(arguments.media.getMediaUrl() ?: ""),
			"thumbnailUrl": wholeAddress(arguments.media.getMediaThumbnailUrl() ?: ""),
			"fileName": getFileFromPath(replace(arguments.media.getMediaUrl() ?: "", "/", "\", "all")),
			"alt": arguments.media.getMediaTitle() ?: "",
			"caption": arguments.media.getMediaCaption() ?: "",
			"type": isNull(mediaTypeRow) ? "" : mediaTypeRow.getMediaTypeStrId(),
			"mimeType": isNull(mimeTypeRow) ? "" : mimeTypeRow.getMimeTypeName(),
			"width": val(arguments.media.getMediaWidth() ?: 0),
			"height": val(arguments.media.getMediaHeight() ?: 0),
			"bytes": val(arguments.media.getMediaSize() ?: 0),
			"created": isNull(mediaDate) ? "" : dateTimeFormat(mediaDate, "yyyy-mm-dd'T'HH:nn:ss")
		};
	}

	public struct function updateMediaDetails(
		required struct actor,
		required numeric mediaId,
		any alt hint="The alt text (MediaTitle). Leave out to keep it.",
		any caption hint="The caption. Leave out to keep it."
	) output="false" hint="Sets a picture's alt text and caption. Returns the picture, or an empty struct when there's no such picture." {
		var media = "";
		requireCapability(arguments.actor, "AssetEditor,EditPost,ReleasePost");
		media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		if (isNull(media)) {
			return {};
		}
		if (structKeyExists(arguments, "alt") and isSimpleValue(arguments.alt)) {
			media.setMediaTitle(left(trim(reReplace(arguments.alt, "<[^>]*>", "", "all")), 255));
		}
		if (structKeyExists(arguments, "caption") and isSimpleValue(arguments.caption)) {
			media.setMediaCaption(left(trim(reReplace(arguments.caption, "<[^>]*>", "", "all")), 1000));
		}
		entitySave(media);
		ormFlush();
		announce("media.updated", { mediaId: arguments.mediaId, actor: arguments.actor });
		return mediaSummary(media);
	}

	public array function findMediaUses(required numeric mediaId) output="false" hint="Where a picture is used: as an enclosure, in a gallery or carousel, as a profile picture, or by its address in any saved text (posts, themes, scenes...). [{ table, column, count, keys }]." {
		var uses = [];
		var media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		var linked = [
			{ table: "Post", column: "EnclosureMediaRef", hql: "SELECT p.PostId FROM Post p WHERE p.EnclosureMedia.MediaId = :id" },
			{ table: "PageCollection", column: "EnclosureMediaRef", hql: "SELECT p.PageCollectionId FROM PageCollection p WHERE p.EnclosureMedia.MediaId = :id" },
			{ table: "PostMedia", column: "MediaRef", hql: "SELECT x.PostMediaId FROM PostMedia x WHERE x.MediaRef.MediaId = :id" },
			{ table: "CommentMedia", column: "MediaRef", hql: "SELECT x.CommentMediaId FROM CommentMedia x WHERE x.MediaRef.MediaId = :id" },
			{ table: "MediaGalleryItem", column: "MediaRef", hql: "SELECT x.MediaGalleryItemId FROM MediaGalleryItem x WHERE x.MediaRef.MediaId = :id" },
			{ table: "CarouselItem", column: "MediaRef", hql: "SELECT x.CarouselItemId FROM CarouselItem x WHERE x.MediaRef.MediaId = :id" },
			{ table: "Users", column: "MediaRef", hql: "SELECT x.UserId FROM Users x WHERE x.MediaRef.MediaId = :id" }
		];
		var link = "";
		var ids = [];
		var found = {};
		var place = "";
		var addresses = [];
		if (isNull(media)) {
			return uses;
		}
		for (link in linked) {
			try {
				ids = ormExecuteQuery(link.hql, { id: javaCast("int", arguments.mediaId) });
			} catch (any cfcatch) {
				continue;
			}
			if (arrayLen(ids)) {
				arrayAppend(uses, { "table": link.table, "column": link.column, "count": arrayLen(ids), "keys": arraySlice(ids, 1, min(20, arrayLen(ids))) });
			}
		}
		// By address: the picture, its WebP partner and its thumbnail. The Media row itself doesn't count.
		addresses = mediaAddresses(media, not nameUsedElsewhere(reReplace(listLast(media.getMediaUrl() ?: "", "/"), "\.[^.]+$", ""), mediaFolderPath(media.getMediaUrl() ?: "")));
		if (arrayLen(addresses)) {
			found = databaseUpdater().replaceInTextColumns(
				containing = addresses,
				transform = function (value) {
					return replaceMediaAddress(arguments.value, addresses, "");
				},
				dryRun = true
			);
			for (place in found.places) {
				// The picture's own row doesn't count; another media row with the same file does.
				if (place.table eq "Media" and arrayFind(place.keys, arguments.mediaId)) {
					arrayDeleteAt(place.keys, arrayFind(place.keys, arguments.mediaId));
					place.count--;
					if (place.count lte 0) {
						continue;
					}
				}
				arrayAppend(uses, place);
			}
		}
		return uses;
	}

	public struct function renameMedia(
		required struct actor,
		required numeric mediaId,
		required string newName hint="The new file name, with or without the extension (the extension can't change)."
	) output="false" hint="Renames a picture's file (and its WebP partner, thumbnail, card and share copies) and changes every saved address of it. Returns { error, errorMessage, item }." {
		var media = "";
		var oldUrl = "";
		var oldName = "";
		var extension = "";
		var baseName = "";
		var newFile = "";
		var folder = "";
		var oldBase = "";
		var copies = [];
		var copy = "";
		var oldAddresses = [];
		var newFolderUrl = "";
		var sharedName = false;
		var mapping = {};
		requireCapability(arguments.actor, "AssetEditor,EditPost,ReleasePost");
		media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		if (isNull(media)) {
			return { "error": true, "errorMessage": "There's no such picture.", "item": {} };
		}
		oldUrl = media.getMediaUrl() ?: "";
		oldName = listLast(oldUrl, "/");
		extension = listLast(oldName, ".");
		oldBase = reReplace(oldName, "\.[^.]+$", "");
		if (reFind("[/\\]|\.\.", arguments.newName)) {
			return { "error": true, "errorMessage": "Give the picture a name, not a path.", "item": {} };
		}
		baseName = reReplaceNoCase(trim(arguments.newName), "\.#extension#$", "", "one");
		baseName = reReplace(baseName, "[^A-Za-z0-9_-]+", "-", "all");
		baseName = reReplace(reReplace(baseName, "-{2,}", "-", "all"), "^-|-$", "", "all");
		if (not len(baseName) or len(baseName) gt 70) {
			return { "error": true, "errorMessage": "Give the picture a name of letters, digits, dashes and underscores (up to 70).", "item": {} };
		}
		newFile = baseName & "." & extension;
		if (newFile eq oldName) {
			return { "error": false, "errorMessage": "", "item": mediaSummary(media) };
		}
		folder = mediaFolderPath(oldUrl);
		if (not len(folder) or not fileExists(folder & oldName)) {
			return { "error": true, "errorMessage": "The picture's file isn't on the server, so it can't be renamed.", "item": {} };
		}
		if (fileExists(folder & newFile) or fileExists(folder & baseName & ".webp")) {
			return { "error": true, "errorMessage": "There's already a picture called #newFile# there.", "item": {} };
		}
		// A picture with the same name in another folder shares the thumbnail, card and share copies: those are copied, not moved.
		sharedName = nameUsedElsewhere(oldBase, folder);

		// A shared thumbnail keeps its address everywhere (its file stays); this picture's own row gets the new one below.
		oldAddresses = mediaAddresses(media, not sharedName);
		newFolderUrl = reReplace(oldUrl, "[^/]+$", "");
		// The files: the picture and its WebP partner (or the original next to a WebP), then the copies in the enclosure folders.
		lock name="galaxieMediaRename" type="exclusive" timeout="30" {
			for (copy in [oldName, oldBase & ".webp", oldBase & ".jpg", oldBase & ".jpeg", oldBase & ".png", oldBase & ".gif"]) {
				if (fileExists(folder & copy) and not structKeyExists(mapping, copy)) {
					mapping[copy] = baseName & "." & listLast(copy, ".");
					fileMove(folder & copy, folder & mapping[copy]);
				}
			}
			for (copy in derivedCopies(structKeyList(mapping))) {
				if (sharedName) {
					fileCopy(copy.path, getDirectoryFromPath(copy.path) & mapping[copy.name]);
				} else {
					fileMove(copy.path, getDirectoryFromPath(copy.path) & mapping[copy.name]);
				}
			}
		}
		// Every saved address of the files, and the media row.
		databaseUpdater().replaceInTextColumns(
			containing = oldAddresses,
			transform = function (value) {
				return replaceMediaAddress(arguments.value, oldAddresses, "", mapping);
			}
		);
		media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		media.setMediaPath(replace(media.getMediaPath() ?: "", oldName, mapping[oldName] ?: newFile));
		if (sharedName and len(media.getMediaThumbnailUrl() ?: "") and listLast(media.getMediaThumbnailUrl(), "/") eq oldName) {
			media.setMediaThumbnailUrl(reReplace(media.getMediaThumbnailUrl(), "[^/]+$", "") & (mapping[oldName] ?: newFile));
		}
		if (len(media.getMediaFileName() ?: "")) {
			media.setMediaFileName(left(mapping[oldName] ?: newFile, 75));
		}
		entitySave(media);
		ormFlush();
		if (structKeyExists(application, "galaxieImageSizes")) {
			structClear(application.galaxieImageSizes);
		}
		try {
			variables.blog.flushGalaxieCache(type="all");
		} catch (any cfcatch) {
		}
		announce("media.renamed", { mediaId: arguments.mediaId, from: oldName, to: mapping[oldName] ?: newFile, actor: arguments.actor });
		return { "error": false, "errorMessage": "", "item": mediaSummary(media) };
	}

	public struct function deleteMedia(
		required struct actor,
		required numeric mediaId
	) output="false" hint="Deletes a picture that isn't used anywhere: its row, its file, its WebP partner, and the thumbnail, card and share copies no other picture shares. A picture that is used is refused, with the places. Returns { deleted, errorMessage, uses }." {
		var media = "";
		var uses = [];
		var folder = "";
		var oldUrl = "";
		var oldName = "";
		var oldBase = "";
		var names = "";
		var copy = "";
		var sharedName = false;
		requireCapability(arguments.actor, "AssetEditor,EditPost,ReleasePost");
		media = entityLoadByPK("Media", javaCast("int", arguments.mediaId));
		if (isNull(media)) {
			return { "deleted": false, "errorMessage": "There's no such picture.", "uses": [] };
		}
		uses = findMediaUses(arguments.mediaId);
		if (arrayLen(uses)) {
			return { "deleted": false, "errorMessage": "The picture is in use, so it wasn't deleted. Take it out of the places listed first.", "uses": uses };
		}
		oldUrl = media.getMediaUrl() ?: "";
		oldName = listLast(oldUrl, "/");
		oldBase = reReplace(oldName, "\.[^.]+$", "");
		folder = mediaFolderPath(oldUrl);
		sharedName = nameUsedElsewhere(oldBase, folder);
		entityDelete(media);
		ormFlush();
		if (len(folder) and len(oldName)) {
			for (copy in [oldName, oldBase & ".webp", oldBase & ".jpg", oldBase & ".jpeg", oldBase & ".png", oldBase & ".gif"]) {
				if (fileExists(folder & copy) and not listFindNoCase(names, copy)) {
					names = listAppend(names, copy);
					try {
						fileDelete(folder & copy);
					} catch (any cfcatch) {
					}
				}
			}
			if (not sharedName) {
				for (copy in derivedCopies(names)) {
					try {
						fileDelete(copy.path);
					} catch (any cfcatch) {
					}
				}
			}
		}
		announce("media.deleted", { mediaId: arguments.mediaId, fileName: oldName, actor: arguments.actor });
		return { "deleted": true, "errorMessage": "", "uses": [] };
	}

	public struct function saveImageFromUrl(
		required struct actor,
		required string address hint="An http or https address of a picture on another site.",
		numeric maxBytes=10485760 hint="The largest picture that is taken (10 MB).",
		string mediaProcessType="enclosure",
		string mediaTitle="",
		any postId=""
	) output="false" hint="Downloads a picture from another site and saves it as an upload. Local and private addresses are refused, and so is anything that isn't a jpg, png, gif or webp picture. Returns what saveImage returns." {
		var problem = remoteAddressProblem(arguments.address);
		var httpResult = {};
		var tempFolder = getTempDirectory() & "galaxie-media-" & createUUID() & "/";
		var fileName = "";
		var tempPath = "";
		var kind = "";
		requireCapability(arguments.actor, "AssetEditor,EditComment,EditPost,ReleasePost");
		if (len(problem)) {
			return { "error": true, "errorMessage": problem, "location": "", "mediaId": "", "mediaActions": "" };
		}
		cfhttp(url=trim(arguments.address), method="get", result="httpResult", getAsBinary="yes", redirect="false", timeout="30", throwOnError="false");
		if (val(httpResult.statusCode) neq 200 or not isBinary(httpResult.fileContent)) {
			return { "error": true, "errorMessage": "The picture couldn't be downloaded (the site answered #httpResult.statusCode#).", "location": "", "mediaId": "", "mediaActions": "" };
		}
		if (arrayLen(httpResult.fileContent) gt arguments.maxBytes) {
			return { "error": true, "errorMessage": "The picture is larger than #int(arguments.maxBytes / 1048576)# MB.", "location": "", "mediaId": "", "mediaActions": "" };
		}
		kind = imageKindOfBytes(httpResult.fileContent);
		if (not len(kind)) {
			return { "error": true, "errorMessage": "That isn't a jpg, png, gif or webp picture.", "location": "", "mediaId": "", "mediaActions": "" };
		}
		fileName = reReplace(listFirst(listLast(listFirst(trim(arguments.address), "?##"), "/"), "."), "[^A-Za-z0-9_-]+", "-", "all");
		fileName = left(len(fileName) ? fileName : "picture", 60) & "." & kind;
		directoryCreate(tempFolder);
		tempPath = tempFolder & fileName;
		fileWrite(tempPath, httpResult.fileContent);
		try {
			return saveImage(
				actor = arguments.actor,
				sourcePath = tempPath,
				mediaProcessType = arguments.mediaProcessType,
				mediaTitle = arguments.mediaTitle,
				postId = arguments.postId,
				makeWebp = true
			);
		} finally {
			try {
				directoryDelete(tempFolder, true);
			} catch (any cfcatch) {
			}
		}
	}

	public string function imageKindOfFile(required string path) output="false" hint="jpg, png, gif or webp, read from the file's first bytes (not its name); empty for anything else (SVG included)." {
		var stream = "";
		var head = "";
		var count = 0;
		try {
			stream = createObject("java", "java.io.FileInputStream").init(arguments.path);
			head = createObject("java", "java.lang.reflect.Array").newInstance(createObject("java", "java.lang.Byte").TYPE, javaCast("int", 16));
			count = stream.read(head);
		} catch (any cfcatch) {
			return "";
		} finally {
			if (isObject(stream)) {
				stream.close();
			}
		}
		return count lt 12 ? "" : imageKindOfBytes(head);
	}

	public string function imageKindOfBytes(required any bytes) output="false" {
		var hex = "";
		if (arrayLen(arguments.bytes) lt 12) {
			return "";
		}
		hex = lCase(binaryEncode(createObject("java", "java.util.Arrays").copyOf(arguments.bytes, javaCast("int", 12)), "hex"));
		if (left(hex, 6) eq "ffd8ff") {
			return "jpg";
		} else if (left(hex, 16) eq "89504e470d0a1a0a") {
			return "png";
		} else if (left(hex, 12) eq "474946383761" or left(hex, 12) eq "474946383961") {
			return "gif";
		} else if (left(hex, 8) eq "52494646" and mid(hex, 17, 8) eq "57454250") {
			return "webp";
		}
		return "";
	}

	public string function remoteAddressProblem(required string address) output="false" hint="Why a picture can't be downloaded from this address (not http or https, or a local or private address), or empty." {
		var match = reFindNoCase("^https?://([^/:?##@]+)(:[0-9]+)?(/|$)", trim(arguments.address), 1, true);
		var host = "";
		var ip = "";
		if (not match.pos[1]) {
			return "The address has to start with https:// (or http://).";
		}
		host = mid(trim(arguments.address), match.pos[2], match.len[2]);
		try {
			for (ip in createObject("java", "java.net.InetAddress").getAllByName(host)) {
				if (ip.isLoopbackAddress() or ip.isSiteLocalAddress() or ip.isLinkLocalAddress() or ip.isAnyLocalAddress() or ip.isMulticastAddress()) {
					return "Pictures can't be taken from a local or private address.";
				}
			}
		} catch (any cfcatch) {
			return "The server name " & host & " couldn't be found.";
		}
		return "";
	}

	private array function mediaAddresses(required any media, boolean withThumbnail=true) output="false" hint="The addresses of a media row's files after the blog's base URL (eg. /enclosures/photo.jpg): the picture, its WebP partner or original, and its thumbnail (left out when a picture of the same name in another folder shares it)." {
		var addresses = [];
		var address = "";
		var base = reReplace(application.baseUrl ?: "", "/$", "");
		for (address in [arguments.media.getMediaUrl() ?: "", arguments.withThumbnail ? (arguments.media.getMediaThumbnailUrl() ?: "") : ""]) {
			if (not len(address)) { continue; }
			address = reReplace(address, "^https?://[^/]+", "");
			if (len(base) and left(address, len(base) + 1) eq base & "/") {
				address = mid(address, len(base) + 1, len(address));
			}
			address = reReplace(address, "^\{baseUrl\}", "");
			if (not reFind("^/(images|enclosures)/", address)) { continue; }
			arrayAppend(addresses, address);
			if (listLast(address, ".") eq "webp") {
				continue;
			}
			arrayAppend(addresses, reReplace(address, "\.[^./]+$", ".webp"));
		}
		return addresses;
	}

	public string function replaceMediaAddress(required string text, required array addresses, string replacement="", struct nameMap={}) output="false" hint="Finds this blog's addresses of the files (the site, the blog's folder or {baseUrl}, then the address) in a text. With a nameMap ({ oldFileName: newFileName }), each one is changed to its new name; without, the text is returned with the first found marked (for findMediaUses)." {
		var baseUrl = application.baseUrl ?: "";
		var domain = reReplaceNoCase(application.blogDomain ?: "", "^www\.", "");
		var alternatives = [];
		var address = "";
		var patternText = "";
		var matcher = "";
		var out = createObject("java", "java.lang.StringBuffer").init();
		var found = "";
		var name = "";
		for (address in arguments.addresses) {
			arrayAppend(alternatives, createObject("java", "java.util.regex.Pattern").quote(javaCast("string", address)));
		}
		if (not arrayLen(alternatives)) {
			return arguments.text;
		}
		patternText = "(?i)(?<![\w.\-/])((?:https?:)?//(?:www\.)?" & createObject("java", "java.util.regex.Pattern").quote(javaCast("string", len(domain) ? domain : "no-such-host.invalid")) & "(?::\d+)?)?"
			& "(\{baseUrl\}|" & createObject("java", "java.util.regex.Pattern").quote(javaCast("string", baseUrl)) & ")"
			& "(" & arrayToList(alternatives, "|") & ")(?![\w.\-])";
		matcher = createObject("java", "java.util.regex.Pattern").compile(patternText).matcher(javaCast("string", arguments.text));
		while (matcher.find()) {
			found = matcher.group(3);
			name = listLast(found, "/");
			if (structIsEmpty(arguments.nameMap)) {
				matcher.appendReplacement(out, matcher.quoteReplacement("[in use]"));
			} else if (structKeyExists(arguments.nameMap, name)) {
				matcher.appendReplacement(out, matcher.quoteReplacement((matcher.group(1) ?: "") & matcher.group(2) & reReplace(found, "[^/]+$", "") & arguments.nameMap[name]));
			} else {
				matcher.appendReplacement(out, matcher.quoteReplacement(matcher.group(0)));
			}
		}
		matcher.appendTail(out);
		return out.toString();
	}

	private string function mediaFolderPath(required string mediaUrl) output="false" hint="The folder on the server of a picture of this blog (ending with a slash), or empty for another site's picture." {
		var address = reReplace(arguments.mediaUrl, "^https?://[^/]+", "");
		var base = reReplace(application.baseUrl ?: "", "/$", "");
		if (len(base) and left(address, len(base) + 1) eq base & "/") {
			address = mid(address, len(base) + 1, len(address));
		}
		if (not reFind("^/(images|enclosures)/", address) or find("..", address)) {
			return "";
		}
		return expandPath(application.baseUrl & reReplace(address, "[^/]+$", ""));
	}

	private boolean function nameUsedElsewhere(required string baseName, required string ownFolder) output="false" hint="Whether a picture with this name (any picture extension) is in another picture folder. The thumbnail, card and share copies go by the name alone, so they are shared then." {
		var root = expandPath(application.baseUrl & "/enclosures");
		var folder = "";
		var extension = "";
		var own = reReplace(replace(arguments.ownFolder, "\", "/", "all"), "/+$", "");
		for (folder in [root & "/", root & "/post/", root & "/gallery/", root & "/carousel/", root & "/comment/", root & "/videos/"]) {
			if (reReplace(replace(folder, "\", "/", "all"), "/+$", "") eq own) { continue; }
			for (extension in ["jpg", "jpeg", "png", "gif", "webp"]) {
				if (fileExists(folder & arguments.baseName & "." & extension)) {
					return true;
				}
			}
		}
		return false;
	}

	private array function derivedCopies(required string fileNames) output="false" hint="The thumbnail, card and share copies of these files (by name) in the enclosure folders: [{ path, name }]." {
		var copies = [];
		var root = expandPath(application.baseUrl & "/enclosures");
		var folder = "";
		var name = "";
		for (folder in ["thumbnails", "cards", "facebook", "twitter", "google/16_9", "google/4_3", "google/1_1", "pinterest", "classic", "lowRes", "mediumRes", "preview"]) {
			for (name in listToArray(arguments.fileNames)) {
				if (fileExists(root & "/" & folder & "/" & name)) {
					arrayAppend(copies, { path: root & "/" & folder & "/" & name, name: name });
				}
			}
		}
		return copies;
	}

	private string function wholeAddress(required string address) output="false" {
		if (left(arguments.address, 1) eq "/" and left(arguments.address, 2) neq "//") {
			// blogHostUrl has the blog's folder (https://www.example.com/blog); the address already starts with it.
			return reReplace(application.blogHostUrl ?: "", "^(https?://[^/]+).*$", "\1") & arguments.address;
		}
		return arguments.address;
	}

	private any function databaseUpdater() output="false" hint="A DatabaseUpdater, for its list of every text column (getTextColumns, replaceInTextColumns)." {
		return createObject("component", application.databaseUpdaterComponentPath).init(application.rootDirectoryPath, application.blogIniPath);
	}

}
