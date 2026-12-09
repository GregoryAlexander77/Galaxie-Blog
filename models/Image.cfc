component displayname="Image" hint="Cfc to convert ColdFusion objects into proper json objects." name="cfJson" {

// 2026-11-21: converted from tags to script (no change in what it does).

public string function getImageUploadDestination(required string mediaProcessType hint="The mediaProcessType is sent in every ajax request when we upload images.") output="false"
		hint="Provides information about an image using the built in ColdFusion cfimage function." {

	// Set our final destination. To reduce potential confilict between the image names, we are saving each type of media in its own folder
	switch (arguments.mediaProcessType) {
		case "comment":
			destination = expandPath("#application.baseUrl#/assets/enclosures/comment");
			break;
		case "enclosure":
			destination = expandPath("#application.baseUrl#/assets/enclosures");
			break;
		case "mediaVideoCoverUrl":
			destination = expandPath("#application.baseUrl#/assets/enclosures/videos");
			break;
		case "gallery":
			destination = expandPath("#application.baseUrl#/assets/enclosures/gallery");
			break;
		case "carousel":
			destination = expandPath("#application.baseUrl#/assets/enclosures/carousel");
			break;
		case "post":
			destination = expandPath("#application.baseUrl#/assets/enclosures/post");
			break;
		case "profilePicture":
			destination = expandPath("#application.baseUrl#/assets/images/photo");
			break;
		case "userBio":
			destination = expandPath("#application.baseUrl#/assets/images/photo");
			break;
		// Theme related images
		case "blogBackgroundImage":
			destination = expandPath("#application.baseUrl#/assets/images/background");
			break;
		case "blogBackgroundImageMobile":
			destination = expandPath("#application.baseUrl#/assets/images/background");
			break;
		case "headerBackgroundImage":
			destination = expandPath("#application.baseUrl#/assets/images/header");
			break;
		case "menuBackgroundImage":
			destination = expandPath("#application.baseUrl#/assets/images/header");
			break;
		case "logoImage":
			destination = expandPath("#application.baseUrl#/assets/images/logo");
			break;
		case "logoImageMobile":
			destination = expandPath("#application.baseUrl#/assets/images/logo");
			break;
		case "defaultLogoImageForSocialMediaShare":
			destination = expandPath("#application.baseUrl#/assets/images/logo");
			break;
		case "footerImage":
			destination = expandPath("#application.baseUrl#/assets/images/logo");
			break;
		/* Page Collection hero images share the plain enclosures folder - matches the imageUrl "Standard
		pathway" fallback in ProxyController.cfc's uploadImage, which already assumes this exact path for any
		mediaProcessType not explicitly listed there. Without this case, destination was left undefined and
		every pageCollectionHero upload threw immediately at the fileExists() check that follows. */
		case "pageCollectionHero":
			destination = expandPath("#application.baseUrl#/assets/enclosures");
			break;
		/* 2026-10-01: same plain enclosures folder as a normal enclosure image - createSocialMediaImages()'s
		own relative-path conventions (facebook/twitter/classic/pinterest crop folders alongside this one)
		need the cover image to live here to keep working unmodified. */
		case "heroCoverImage":
			destination = expandPath("#application.baseUrl#/assets/enclosures");
			break;
	}

	// The following logic uses or statements
	if (arguments.mediaProcessType contains 'header') {
		destination = expandPath("#application.baseUrl#/assets/images/header");
	} else if (arguments.mediaProcessType contains 'window') {
		destination = expandPath("#application.baseUrl#/assets/images/windows");
	} else if (arguments.mediaProcessType contains 'pod') {
		destination = expandPath("#application.baseUrl#/assets/images/pods");
	} else if (arguments.mediaProcessType contains 'footer') {
		destination = expandPath("#application.baseUrl#/assets/images/footer");
	}

	// Return it.
	return destination;

}

public struct function getImageInfo(required string imageUrl hint="provide the full path to the image.") output="false" hint="Provides information about an image using the built in ColdFusion cfimage function." {

	cfimage(action="info", source=arguments.imageUrl, structname="imageInfo");

	// Return the structure.
	return imageInfo;

}

public string function getImageOrientation(required string imageUrl hint="provide the full path to the image.") output="false" hint="Returns a string which will be either landscape or portrait." {

	cfimage(action="info", source=arguments.imageUrl, structname="imageInfo");

	if (imageInfo.width gt imageInfo.height) {
		orientation = "landscape";
	} else if (imageInfo.width lt imageInfo.height) {
		orientation = "portrait";
	} else {
		orientation = "portrait";
	}

	// Return the orientation.
	return orientation;

}

public string function createThumbnail(required string imagePath hint="Provide the path to the image.", required string imageName hint="The image name.", string destination="" hint="This has logic to determine the destination, but you can over-ride it.") output="false" hint="Creates thumbnail images 235 width by 138. These are used in the administrative interface as well as used for gallery thumbnail images when creating a gallery." {

	debug = false;

	thumbNailWidth = "235";
	thumbNailHeight = "138";

	if (len(arguments.destination)) {
		// Set the destination if specified.
		destination = expandPath(arguments.destination);
	} else {
		// Set the default destination (#application.baseUrl#\assets\enclosures\thumbnails).
		destination = expandPath("#application.baseUrl#\assets\enclosures\thumbnails");
	}

	if (debug) { writeOutput("Destination:#destination#\#arguments.imageName#<br/>"); }

	if (debug) { writeOutput("Reading image from: #destination#\#arguments.imagePath#<br/>"); }
	// Read the image to determine how to scale it
	cfimage(action="info", source=arguments.imagePath, structname="origImageInfo");
	if (debug) { writeDump(var=origImageInfo); }

	if (debug) { writeOutput("Original image width: #origImageInfo.width# height: #origImageInfo.height#<br/>"); }

	// Create the new image that we will be working with
	thumbnail = imageNew(arguments.imagePath);

	// If the image is twice as large as the desired thumbnail, shrink it down a bit before we crop it. Without this we will end up cropping tiny portion of the center of the image.
	if ((origImageInfo.width * 2) gte thumbNailWidth) {
		// Precrop the new image. For portrait images, we are going to resize the image to 300 pixels wide (ImageResize(image, width, height). If the height is blank it will resize the image proportionally)
		imageResize(thumbnail, 300, '');
	}

	// Read the image to determine how to scale it
	cfimage(action="info", source=thumbnail, structname="thumbnailInfo");

	if (debug) { writeOutput("New thumbnail (before center crop) width: #thumbnailInfo.width# height: #thumbnailInfo.height#<br/>"); }

	// Handle landscape images. Here we will determine the image ratio to determine the new height while using the known thumbnail width.
	if (getImageOrientation(imagePath) eq 'landscape') {

		// Determine the new height of the images while preserving the aspect ratio of 235 x 138.
		newHeight = ratioCalculator(thumbnailInfo.width, thumbnailInfo.height, thumbNailWidth);
		// Crop the image from the center (centerCrop(path, originalWidth, originalHeight, newWidth, newHeight))
		if (debug) { writeOutput("Invoking centerCrop(thumbnail, #thumbnailInfo.width#, #thumbnailInfo.height#, #thumbNailWidth#, #newHeight#)<br/>"); }
		thumbnail = centerCrop(thumbnail, thumbnailInfo.width, thumbnailInfo.height, thumbNailWidth, newHeight);

	} else {
		// Handle portrait images. Here we will determine the image ratio to determine the new width while using the known thumbnail height.

		// Determine the new height of the images while preserving the aspect ratio of 235 x 138.
		newHeight = ratioCalculator(thumbnailInfo.width, thumbnailInfo.height, thumbNailWidth);
		// Crop the top and bottom of the original image from the center (horizontalCrop(path, originalHeight, newHeight).
		if (debug) { writeOutput("Invoking horizontalCrop(thumbnail, #thumbnailInfo.height#, #thumbNailHeight#, #thumbNailWidth#)<br/>"); }
		thumbnail = horizontalCrop(thumbnail, thumbnailInfo.height, thumbNailHeight, thumbnailWidth);
	}

	// Save the modified image to a file.
	try {
		cfimage(source=thumbnail, action="write", destination="#destination#\#arguments.imageName#", overwrite="yes");
	} catch (any cfcatch) {
		destination = "";
		error = "Folder permissions issue";
	}
	// And set permissions on Linux. This should set the following permissions: owner all, group read, other read
	fileSetAccessMode("#destination#\#arguments.imageName#", "644");

	return destination;

}

public string function createCardImage(required string imagePath hint="The full path to the uploaded picture.", numeric quality="0.8") output="false"
		hint="The picture for a post's card on the home page and the other card lists (2026-10-31, owner: the cards showed the full-size upload - up to 1580px and 200KB - in a card a few hundred pixels wide). The picture scaled down to 640px wide, its shape kept (the card's CSS crops it), as WebP where the engine writes WebP, else in the picture's own format. Saved in /assets/enclosures/cards/ under the picture's name. Returns its address (application.baseUrl/enclosures/cards/name), or an empty string when it could not be made. A picture already 640px wide or smaller is copied as it is." {
	var cardWidth = 640;
	var folder = expandPath(application.baseUrl & "/assets/enclosures/cards");
	var baseName = reReplaceNoCase(getFileFromPath(arguments.imagePath), "\.[^.]+$", "");
	var extension = lCase(listLast(getFileFromPath(arguments.imagePath), "."));
	var fileName = "";
	var picture = "";
	try {
		/* Readable by the web server (2026-10-31): on galaxieblog.org Lucee runs as root and made the folder root-only, so Apache
		answered 403 for every card picture. Windows ignores the mode. */
		if (not directoryExists(folder)) {
			cfdirectory(action="create", directory=folder);
			try { fileSetAccessMode(folder, "755"); } catch (any cfcatch) {}
		}
		// An animated GIF keeps its animation only as a GIF, so it is copied as it is.
		if (extension eq "gif") {
			fileName = getFileFromPath(arguments.imagePath);
			cffile(action="copy", source=arguments.imagePath, destination="#folder#/#fileName#", nameconflict="overwrite");
		} else {
			/* WebP where the engine writes it; otherwise JPG (2026-10-31: ColdFusion 2023 can't write WebP, so a WebP picture's
			card failed there - PNG keeps its own format, for transparency). */
			fileName = baseName & "." & (application.imageEngineSupportsWebP ? "webp" : (extension eq "png" ? "png" : "jpg"));
			picture = imageRead(arguments.imagePath);
			if (imageGetWidth(picture) gt cardWidth) {
				imageResize(picture, cardWidth, "", "highQuality");
			}
			imageWrite(picture, folder & "/" & fileName, arguments.quality, true);
		}
		try { fileSetAccessMode(folder & "/" & fileName, "644"); } catch (any cfcatch) {}
		return application.baseUrl & "/assets/enclosures/cards/" & fileName;
	} catch (any cfcatch) {
		return "";
	}
}

	public string function createWebpCopy(required string imagePath, numeric quality="0.8") output="false" hint="A WebP copy of an uploaded picture, for a browser that can't make one (Safari). Returns its full path in the temporary folder, or empty when it can't be made or isn't clearly smaller." {
		var copyPath = getTempDirectory() & "galaxie-" & createUUID() & ".webp";
		try {
			imageWrite(imageRead(arguments.imagePath), copyPath, min(arguments.quality, 0.95), true);
			if (getFileInfo(copyPath).size lt getFileInfo(arguments.imagePath).size * 0.9) {
				return copyPath;
			}
		} catch (any cfcatch) {
		}
		try {
			if (fileExists(copyPath)) {
				fileDelete(copyPath);
			}
		} catch (any cfcatch) {
		}
		return "";
	}

	public void function saveCardCopy(required string pictureFile hint="The uploaded picture's file name.", required string cardCopy hint="The full path to the browser's WebP, or empty.") output="false" hint="Puts the WebP card the browser made (galaxiePictures.js) next to the card createCardImage made, or removes the old WebP when there is no new one. photo.png and photo.jpg share one WebP name, so with a card of the other kind there, neither gets a WebP." {
		var baseName = reReplace(arguments.pictureFile, "\.[^.]+$", "");
		var folder = expandPath(application.baseUrl & "/assets/enclosures/cards");
		var otherKind = folder & "/" & baseName & (listLast(arguments.pictureFile, ".") eq "png" ? ".jpg" : ".png");
		try {
			if (len(arguments.cardCopy) and directoryExists(folder) and not fileExists(otherKind)) {
				cffile(action="move", source=arguments.cardCopy, destination="#folder#/#baseName#.webp", mode="644", nameconflict="overwrite");
			} else {
				if (len(arguments.cardCopy)) {
					fileDelete(arguments.cardCopy);
				}
				if (fileExists(folder & "/" & baseName & ".webp")) {
					fileDelete(folder & "/" & baseName & ".webp");
				}
			}
		} catch (any cfcatch) {
			// The card createCardImage made is used.
		}
	}

	public string function getCardImageUrl(required string imageUrl) output="false" hint="The card-sized copy of a post's picture (createCardImage) when it exists, or else the address given. Takes a picture's address (/blog/enclosures/name.jpg) and looks for /assets/enclosures/cards/name.webp, then name.jpg (or the picture's own format)." {
		var fileName = getFileFromPath(arguments.imageUrl);
		var baseName = reReplaceNoCase(fileName, "\.[^.]+$", "");
		var candidate = "";
		if (not len(fileName) or not reFindNoCase("\.(jpe?g|png|webp|gif)$", fileName)) {
			return arguments.imageUrl;
		}
		cfloop(list="#baseName#.webp,#fileName#,#baseName#.jpg,#baseName#.png", index="candidate") {
			if (fileExists(expandPath(application.baseUrl & "/assets/enclosures/cards/" & candidate))) {
				return application.baseUrl & "/assets/enclosures/cards/" & candidate;
			}
		}
		return arguments.imageUrl;
	}

public struct function getResponsiveImage(required string imageUrl hint="The picture's address, eg. /blog/enclosures/name.jpg.", required numeric width hint="The picture's own width in pixels.", numeric quality="0.8") output="false"
		hint="Smaller copies of the picture at the top of a post, for phones (2026-12-07, PageSpeed Insights: a 1439 pixel, 175 KB JPEG was sent to a phone that showed it 576 pixels wide, and as a JPEG, not WebP). Made the first time the post is shown, in /assets/enclosures/sizes/ (the same folders under it as the picture's own), 640, 960 and 1280 pixels wide where the picture is wider than that, and made again when the picture changes. As WebP where the engine writes WebP, plus a full-size WebP of a JPG or PNG; else in the picture's own format (ColdFusion 2023 can't write WebP). Returns { srcset, webp }: srcset for an img (webp false) or for a WebP source in a picture element (webp true), and srcset empty when there are no copies (a picture that isn't in /assets/enclosures/, is 640 pixels wide or less, is a GIF, or could not be read): then the page shows the picture alone, as before." {
	var result = { srcset: "", webp: false };
	var root = application.baseUrl & "/assets/enclosures/";
	var relative = "";
	var path = "";
	var extension = "";
	var copyExtension = "";
	var folder = "";
	var folderUrl = "";
	var baseName = "";
	var widths = [];
	var w = 0;
	var entries = [];
	var copyPath = "";
	var stamp = "";
	var picture = "";
	var copy = "";
	if (not structKeyExists(application, "galaxieResponsiveImages") or structCount(application.galaxieResponsiveImages) gt 5000) {
		application.galaxieResponsiveImages = {};
	}
	try {
		if (left(arguments.imageUrl, len(root)) neq root or find("..", arguments.imageUrl) or find("?", arguments.imageUrl) or arguments.width lte 640) {
			return result;
		}
		relative = mid(arguments.imageUrl, len(root) + 1, len(arguments.imageUrl));
		// Not the copies the blog makes itself.
		if (reFindNoCase("^(sizes|cards|facebook|twitter|google|pinterest|classic|instagram|linkedin)/", relative)) {
			return result;
		}
		extension = lCase(listLast(relative, "."));
		if (not listFind("jpg,jpeg,png,webp", extension) or (extension eq "webp" and not application.imageEngineSupportsWebP)) {
			return result;
		}
		path = expandPath(arguments.imageUrl);
		if (not fileExists(path)) {
			return result;
		}
		stamp = dateTimeFormat(getFileInfo(path).lastModified, "yyyymmddHHnnss") & "-" & arguments.width;
		if (structKeyExists(application.galaxieResponsiveImages, arguments.imageUrl) and application.galaxieResponsiveImages[arguments.imageUrl].stamp eq stamp) {
			return duplicate(application.galaxieResponsiveImages[arguments.imageUrl].result);
		}
		copyExtension = application.imageEngineSupportsWebP ? "webp" : extension;
		folderUrl = root & "sizes/" & reReplace(relative, "[^/]+$", "");
		folder = expandPath(folderUrl);
		if (not listFind("/,\", right(folder, 1))) { folder = folder & "/"; }
		baseName = reReplaceNoCase(getFileFromPath(path), "\.[^.]+$", "");
		for (w in [640, 960, 1280]) {
			if (w lt arguments.width) { arrayAppend(widths, w); }
		}
		// A full-size WebP of a JPG or PNG.
		if (copyExtension neq extension) { arrayAppend(widths, arguments.width); }
		cflock(name="galaxieResponsiveImage_" & hash(path), type="exclusive", timeout="30") {
			for (w in widths) {
				copyPath = folder & baseName & "-" & w & "." & copyExtension;
				if (not fileExists(copyPath) or dateCompare(getFileInfo(copyPath).lastModified, getFileInfo(path).lastModified) lt 0) {
					/* Each new folder readable by the web server, one at a time (see createCardImage: on galaxieblog.org Lucee runs as root
					and made folders root-only, and Apache answered 403). */
					if (not directoryExists(folder)) {
						var level = expandPath(root & "sizes");
						for (var part in listToArray("/" & reReplace(relative, "[^/]+$", ""), "/")) {
							if (not directoryExists(level)) {
								cfdirectory(action="create", directory=level);
								try { fileSetAccessMode(level, "755"); } catch (any cfcatch) {}
							}
							level = level & "/" & part;
						}
						if (not directoryExists(level)) {
							cfdirectory(action="create", directory=level);
							try { fileSetAccessMode(level, "755"); } catch (any cfcatch) {}
						}
					}
					if (not isImage(picture)) { picture = imageRead(path); }
					copy = imageCopy(picture, 0, 0, imageGetWidth(picture), imageGetHeight(picture));
					if (w lt imageGetWidth(copy)) { imageResize(copy, w, "", "highQuality"); }
					imageWrite(copy, copyPath, arguments.quality, true);
					try { fileSetAccessMode(copyPath, "644"); } catch (any cfcatch) {}
				}
			}
		}
		for (w in widths) {
			arrayAppend(entries, folderUrl & baseName & "-" & w & "." & copyExtension & " " & w & "w");
		}
		if (copyExtension eq extension) {
			// The picture itself is the largest.
			arrayAppend(entries, arguments.imageUrl & " " & arguments.width & "w");
		}
		result.srcset = arrayToList(entries, ", ");
		result.webp = (copyExtension neq extension);
		application.galaxieResponsiveImages[arguments.imageUrl] = { stamp: stamp, result: duplicate(result) };
	} catch (any cfcatch) {
		result = { srcset: "", webp: false };
	}
	return result;
}

public any function createSocialMediaImages(
	required string imagePath hint="Provide the path to the image.",
	required string socialMediaPlatform hint="Provide the social media platform. The valid arguments are: facebook, twitter, instagram, linkedIn, google, pinterest, and classic. Logic will determine the best size for the image to fit the platform's image share specification. 'classic' is the universal 1200x900 fallback crop, always generated - see seoMetaTags.cfm. 'pinterest' (1000x1500) is only generated when the source image clears that full threshold - there is no smaller fallback tier for it, so createSocialMediaImages() returns false and writes nothing when it doesn't qualify.",
	string socialMediaImageType="" hint="Unless you're trying to create Google images, this argument is optional in order to over-ride the default logic and force the type of image format that you want. If you specify this argument, it will over-ride the socialMediaPlatform argument. Logic will still be used to see if the images are valid for the large image types and substitute smaller images when necessary. Valid arguments are: facebookSharedImage, facebookLinkSquareImage, facebookLinkRectangleImage, twitterInstreamImage, twitterInstreamMinimumImage, instagramImage, instagramMinimumImage, linkedInImage, linkedInMinimumImage, google16_9Image, google4_3Image, google1_1Image, pinterestImage, and classicGalaxieBlogImage. This argument must be present when creating google images.",
	numeric quality="0.8" hint="Passed straight through to every cfimage write's own quality attribute (0.1-1.0) - both the original-format file and its webp companion. Defaults to match BlogOption's own DefaultImageQuality default, so a caller that doesn't pass this explicitly still gets sensible site-wide compression rather than CF's own unrelated default."
) output="false" hint="Creates images for social media sharing." {

	// Set output to true when debugging
	imageDebug = false;

	/* None of this function's locals are var-scoped (pre-existing), so they persist on the CFC instance
	between calls - ProxyController.cfc's upload flow instantiates ImageObj once and calls this function
	repeatedly (facebook, twitter, google x3, pinterest, classic) in the same request. Every other variable here
	gets unconditionally reassigned before use each call, but skipSocialMediaImage is only conditionally SET (in
	the pinterestImage/qualifying-check cfcase) and never explicitly cleared - without this reset, a Pinterest
        call that skips would leave skipSocialMediaImage=true lingering for classic (or any call after it) to
	incorrectly bail out on too. */
	skipSocialMediaImage = false;

	// Set the arguments. These may need to be updated anually.
	// Facebook shared image.
	facebookSharedImageWidth = 1200;
	facebookSharedImageHeight = 630;
	// Shared links
	facebookLinkSquareImageWidth = 116;
	facebookLinkSquareImageHeight = 116;
	facebookLinkRectangleImageWidth = 484;
	facebookLinkRectangleImageHeight = 252;
	// Twitter instream photo. Used to be a 2x1 ratio. Now at 1:91x1
	twitterInstreamImageWidth = 1200; // Used to be 1024
	twitterInstreamImageHeight = 628; // Used to be 512
	twitterInstreamMinimumImageWidth = 518;
	twitterInstreamMinimumImageHeight = 226;
	// Instagram photo size
	instagramImageWidth = 1080;
	instagramImageHeight = 1080;

	instagramMinimumImageWidth = 600;
	instagramMinimumImageHeight = 315;
	// Linked in
	linkedInImageWidth = 1128;
	linkedInImageHeight = 376;
	linkedInMinimumImageWidth = 502;
	linkedInMinimumImageHeight = 282;
	// Google images for structured data
	google16_9ImageWidth = 1200;
	google16_9ImageHeight = 675;
	google4_3ImageWidth = 1100;
	google4_3ImageHeight = 825;
	google1_1ImageWidth = 630; // I can't find the mimimum size other than having a certain number of pixels (minimum of 50K pixels)
	google1_1ImageHeight = 630;
	/* Pinterest pin image (2:3 portrait) - no smaller "minimum" fallback tier like the other platforms get.
	A looser/smaller crop from a landscape source doesn't fix the actual problem (wrong shape, not too few
	pixels) - it just makes the same bad crop at lower resolution. So this either clears the full threshold or
	Pinterest generation is skipped for that image entirely - see the pinterest cfcase below. */
	pinterestImageWidth = 1000;
	pinterestImageHeight = 1500;
	/* The universal fallback/default crop - matches the "classic" 1200x900 (4:3) master image convention used
	before the site moves to a higher-res master. Always generated (no qualifying gate, unlike Pinterest) - see
	the classic cfcase below - since its whole purpose is to be the thing seoMetaTags.cfm falls back to when no
	platform-specific crop exists, instead of silently serving the full uncropped original. */
	classicGalaxieBlogImageWidth = 1200;
	classicGalaxieBlogImageHeight = 900;

	// Read the image to determine how to scale it
	cfimage(action="info", source=imagePath, structname="imageInfo");

	if (imageDebug) { writeOutput("Original image width: #imageInfo.width# height: #imageInfo.height#<br/>"); }

	// If the socialMediaImageType was not specified in the arguments, determine the type of image format that should be used.
	if (arguments.socialMediaImageType eq '') {
		switch (socialMediaPlatform) {
			case "facebook":
				// Is the original image larger or smaller than Facebook's large image size? If larger, use the larger image dimensions specified by the social media platform. If the original image is smaller, use a smaller sized image. We are going to use similiar logic for every social media platform.
				if (imageInfo.width gte facebookSharedImageWidth and imageInfo.height gte facebookSharedImageHeight) {
					// Use the larger social media format.
					socialMediaImageType = "facebookSharedImage";
				} else {
					if (imageInfo.width gte facebookLinkRectangleImageWidth and imageInfo.height gte facebookLinkRectangleImageHeight) {
						socialMediaImageType = "facebookLinkRectangleImage";
					} else { // if imageInfo.width gte facebookLinkRectangleImageWidth and imageInfo.height gte facebookLinkRectangleImageHeight
						// Use the facebookLinkSquareImage
						socialMediaImageType = "facebookLinkSquareImage";
					} // if imageInfo.width gte facebookLinkRectangleImageWidth and imageInfo.height gte facebookLinkRectangleImageHeight
				}
				break;
			case "twitter":
				if (imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight) {
					// Large twitter format
					socialMediaImageType = "twitterInstreamImage";
				} else { // if imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight
					// Minumum twitter format.
					socialMediaImageType = "twitterInstreamMinimumImage";
				} // if imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight
				break;
			case "instagram":
				if (imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight) {
					// Large twitter format
					socialMediaImageType = "instagramImage";
				} else {
					// Minumum twitter format.
					socialMediaImageType = "instagramMinimumImage";
				}
				break;
			case "linkedIn":
				if (imageInfo.width gte linkedInImageWidth and imageInfo.height gte linkedInImageHeight) {
					socialMediaImageType = "linkedInImage";
				} else {
					socialMediaImageType = "linkedInMinimumImage";
				}
				break;
			case "pinterest":
				/* The real qualify-or-skip check happens below (socialMediaImageType switch), same place every
				other platform's real check happens - this just names the intended type. */
				socialMediaImageType = "pinterestImage";
				break;
			case "classic":
				socialMediaImageType = "classicGalaxieBlogImage";
				break;
		}
	}

	// Preset the preCrop var.
	preCrop = false;

	// We are going to replicate the same logic as above even if the socialMediaImageType is specified to make sure that the size of the image matches the chosen social media image type.
	switch (socialMediaImageType) {
		case "facebookSharedImage":
			// Is the original image larger or smaller than the large image size? If larger, use the larger image dimensions specified by the social media platform. If the original image is smaller, use the miniumum size. We are going to use the same logic for every social media type.
			if (imageInfo.width gte facebookSharedImageWidth and imageInfo.height gte facebookSharedImageHeight) {
				// Use the larger social media format.
				thisImageWidth = facebookSharedImageWidth;
				thisImageHeight = facebookSharedImageHeight;
			} else {
				// Use the rectangular facebook format.
				thisImageWidth = facebookLinkRectangleImageWidth;
				thisImageHeight = facebookLinkRectangleImageHeight;
				preCrop = true;
			}
			break;
		// Intermediate sized facebook rectangular image.
		case "facebookLinkRectangleImage":
			preCrop = true;
			if (imageInfo.width gte facebookLinkRectangleImageWidth and imageInfo.height gte facebookLinkRectangleImageHeight) {
				thisImageWidth = facebookLinkRectangleImageWidth;
				thisImageHeight = facebookLinkRectangleImageHeight;
			} else {
				// Use the facebookLinkSquareImage
				thisImageWidth = facebookLinkSquareImageWidth;
				thisImageHeight = facebookLinkSquareImageHeight;
			}
			break;
		// The smallest facebook image.
		case "facebookLinkSquareImage":
			preCrop = true;
			// This does not need any checking. It is already the smallest image format for Facebook.
			thisImageWidth = facebookLinkSquareImageWidth;
			thisImageHeight = facebookLinkSquareImageHeight;
			break;
		// Large twitter image.
		case "twitterInstreamImage":
			if (imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight) {
				// Large twitter format
				thisImageWidth = twitterInstreamImageWidth;
				thisImageHeight = twitterInstreamImageHeight;
			} else {
				// Minumum twitter format.
				preCrop = true;
				thisImageWidth = twitterInstreamMinimumImageWidth;
				thisImageHeight = twitterInstreamMinimumImageHeight;
			}
			break;
		// Smallest twitter image.
		case "twitterInstreamMinimumImage":
			// Minumum twitter format.
			preCrop = true;
			thisImageWidth = twitterInstreamMinimumImageWidth;
			thisImageHeight = twitterInstreamMinimumImageHeight;
			break;
		case "instagramImage":
			if (imageInfo.width gte instagramImageWidth and imageInfo.height gte instagramImageHeight) {
				thisImageWidth = instagramImageWidth;
				thisImageHeight = instagramImageHeight;
			} else {
				preCrop = true;
				thisImageWidth = instagramMinimumImageWidth;
				thisImageHeight = instagramMinimumImageHeight;
			}
			break;
		case "instagramMinimumImage":
			preCrop = true;
			thisImageWidth = instagramMinimumImageWidth;
			thisImageHeight = instagramMinimumImageHeight;
			break;
		// Large twitter image.
		case "linkedInImage":
			// Linked in images can't be pre-cropped. They're too narrow and wide.
			if (imageInfo.width gte linkedInImageWidth and imageInfo.height gte linkedInImageHeight) {
				thisImageWidth = linkedInImageWidth;
				thisImageHeight = linkedInImageHeight;
			} else {
				thisImageWidth = linkedInMinimumImageWidth;
				thisImageHeight = linkedInMinimumImageHeight;
			}
			break;
		// Smallest linkedin image.
		case "linkedInMinimumImage":
			// Linked in images can't be pre-cropped. They're too narrow and wide.
			thisImageWidth = linkedInMinimumImageWidth;
			thisImageHeight = linkedInMinimumImageHeight;
			break;
		// Google images.
		// 16x9 format.
		case "google16_9Image":
			thisImageWidth = google16_9ImageWidth;
			thisImageHeight = google16_9ImageHeight;
			break;
		// 4x3 format.
		case "google4_3Image":
			thisImageWidth = google4_3ImageWidth;
			thisImageHeight = google4_3ImageHeight;
			break;
		case "google1_1Image":
			// Don't precrop this, even though it is small, the 630 height will cause an error on landscape images.
			thisImageWidth = google1_1ImageWidth;
			thisImageHeight = google1_1ImageHeight;
			break;
		/* Pinterest - the real qualify-or-skip check. Unlike every other platform above, there is no smaller
		fallback tier: if the source doesn't clear the full 1000x1500 threshold, we skip Pinterest for this image
		entirely (see the skipSocialMediaImage check just below) rather than force a crop that would just be the
		same bad shape at a lower resolution. */
		case "pinterestImage":
			if (imageInfo.width gte pinterestImageWidth and imageInfo.height gte pinterestImageHeight) {
				thisImageWidth = pinterestImageWidth;
				thisImageHeight = pinterestImageHeight;
			} else {
				skipSocialMediaImage = true;
			}
			break;
		/* The universal default/fallback crop - always generated, no qualifying gate. If the source is smaller
		than 1200x900 the shared landscape/portrait branch below already clamps to the source's own native size
		(see its "imageInfo.width gte thisImageWidth" check) rather than failing, so this never needs to skip. */
		case "classicGalaxieBlogImage":
			thisImageWidth = classicGalaxieBlogImageWidth;
			thisImageHeight = classicGalaxieBlogImageHeight;
			break;
	}

	/* Bail out cleanly (no crop, no file written) rather than falling through to the pre-crop/crop logic below
	with thisImageWidth/thisImageHeight still undefined, which would throw. */
	if (isDefined("skipSocialMediaImage") and skipSocialMediaImage) {
		return false;
	}

	// Before we proceed, make one final check to see if the larger facebook or twitter images are really big and determine if we should crop them too. In my testing, I uploaded large images that were 4032 pixels in width and the center cropped image only got a tiny portion of the original image. Here we are checking to see if the image is twice as large as the final image that we want to crop to- if it is, we're going to pre-crop these large images too. Excludes pinterestImage/classicGalaxieBlogImage: that check assumes a wide/landscape target (like every other case here), and would trigger it by coincidence (1000*2 >= 1200, 1200*2 >= 1200) even though both of those types' own thresholds above already guarantee enough real resolution - the plain landscape/portrait branch below (which uses the real original dimensions via getImageOrientation/centerCrop/horizontalCrop) handles both correctly without a preCrop pass.
	if (listFindNoCase("pinterestImage,classicGalaxieBlogImage", socialMediaImageType) eq 0 and (thisImageWidth * 2) gte facebookSharedImageWidth) {
		preCrop = true;
	}

	if (imageDebug) { writeOutput("socialMediaImageType: #socialMediaImageType# thisImageWidth: #thisImageWidth# thisImageHeight: #thisImageHeight#<br/>"); }

	// Handle small image formats- facebook squares and rectangles, the twitter and instagram minimum images, and really large images. We will pre-crop these images to get a larger part of the image, and then crop it again in the center.
	if (preCrop) {

		// Create a new image
		shareImage = imageNew(imagePath);

		// Handle small images.
		// This logic is only invoked for Facebook rectangle links.
		if (socialMediaImageType eq 'facebookLinkRectangleImage') {

			// Resize the new image. For portrait images, we are going to resize the image to 550 pixels wide (ImageResize(image, width, height). If the height is blank it will resize the image proportionally)
			imageResize(shareImage, 550, '');
			// We know the width of the new image that was just created (550), now get its height
			shareImageHeight = imageGetHeight(shareImage);
			// Crop the resized image from the center (centerCrop(path/image, originalWidth, originalHeight, newWidth, newHeight). We don't need to determine an aspect ratio. It is a square.
			shareImage = centerCrop(shareImage, 550, shareImageHeight, thisImageWidth, thisImageHeight);

		} else { // if (socialMediaImageType eq 'facebookLinkRectangleImage'

			// Determine how tiny we should pre-crop the image. We're going to crop this thing twice.
			if (socialMediaImageType eq 'facebookLinkSquareImage') {
				// Handle Facebook link square images. These are very small and are 116x116.
				preCropSize = 250;
			} else if (socialMediaImageType eq 'twitterInstreamMinimumImage') {
				// Handle twitter minumum. This is not as tiny as the facebook squre image.
				preCropSize = 550;
			} else if (socialMediaImageType eq 'instagramMinimumImage') {
				// The instagram minimum is the largest small image from them all.
				preCropSize = 750;
			} else if (socialMediaImageType eq 'linkedInImage') {
				// The linked in images are very narrow and wide
				preCropSize = 1000;
			// Crop the larger sized images if necessary
			} else if (socialMediaImageType eq 'facebookSharedImage' or socialMediaImageType eq 'twitterInstreamImage') {
				// Both the facebook and twitter large images are at 1200 wide. We need to crop it at 1500 in case if it is a portrait image
				preCropSize = 1500;
			} else {
				// The Google types (google16_9Image, google4_3Image, google1_1Image) are pre-cropped by the "really large image" check above but had no case of their own here, so preCropSize was never set for them. This function's locals aren't var-scoped, so they silently reused whatever the previous call on the same Image object left behind (1500 from Twitter in ProxyController.cfc's upload flow). Set it explicitly - 1500 matches what they always got in practice.
				preCropSize = 1500;
			}
			// Make sure the resized image is still tall enough for the target height, otherwise centerCrop() returns nothing and no file is written (without an error). Resizing to a fixed width only works for images that aren't too wide: a 1676x900 source resized to 1500 wide is only 805 high, short of google4_3Image's 825, so the 4:3 crop was silently skipped for wide images while a 1350x900 source (1500x1000 after the resize) worked (found 2026-10-12). Widen the pre-crop just enough to cover the target height (the +1 absorbs the resize's rounding).
			preCropMinimumWidth = ceiling(thisImageHeight * imageInfo.width / imageInfo.height) + 1;
			if (preCropSize lt preCropMinimumWidth) {
				preCropSize = preCropMinimumWidth;
			}
			// We are going to resize the new image to the precrop size and then crop it again. I want extra space to make sure that it fits our target size. We are putting in a blank argument for the height in order to keep the aspect ratio of the original image (ImageResize(image, width, height). If the height is blank it will resize the image proportionally)
			imageResize(shareImage, preCropSize, '');
			// We know the width of the new image that was just created (250), now get its height
			shareImageHeight = imageGetHeight(shareImage);
			// Crop the resized image from the center (centerCrop(path/image, originalWidth, originalHeight, newWidth, newHeight). We don't need to determine an aspect ratio. It is a square.
			shareImage = centerCrop(shareImage, preCropSize, shareImageHeight, thisImageWidth, thisImageHeight);

		} // if (socialMediaImageType eq 'facebookLinkRectangleImage'

		// Save the modified image to a file.
		if (isDefined("shareImage")) {
			if (imageDebug) {
				writeDump(var=shareImage);
				writeOutput("
					Source: #shareImage# Destination: #getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#
					");
			}

			/* Ensure the destination directory exists - other Galaxie Blog installations (or a brand new
			platform folder like pinterest/classic on this one) may not have it pre-created. */
			socialMediaDestinationDir = getDirectoryFromPath(getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType));
			if (not directoryExists(socialMediaDestinationDir)) {
				cfdirectory(action="create", directory=socialMediaDestinationDir);
			}

			// Write the image
			cfimage(source=shareImage, action="write", destination=getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), overwrite="yes", quality=arguments.quality);
			// And set permissions on Linux. This should set the following permissions: owner all, group read, other read
			fileSetAccessMode("#getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#", "644");

			/* Also write a webp companion, matching the master enclosure image's own jpg+webp convention.
			Fixes seoMetaTags.cfm's fallback chain silently serving the full uncropped original whenever a
			post's MediaUrl points to a .webp file - these crop folders never had a matching .webp file for
			that lookup to find. */
			/* Guarded: WebP write support is Lucee (2.0 image extension+) and ColdFusion 2025+ only - a
			CF2023-or-earlier install has no native WebP support at all and would throw here. Skip cleanly
			rather than error and abort the rest of this function's caller-side cftry (which would otherwise
			also skip every social platform queued up after this one in the same request). */
			if (application.imageEngineSupportsWebP) {
				webpDestination = reReplaceNoCase(getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), "\.[^.]+$", ".webp");
				// imageWrite with a .webp file name, not &lt;cfimage format="webp"&gt;: Lucee's cfimage tag only accepts gif, jpg, png, tiff and bmp for its format attribute even though Lucee writes WebP fine, so on Lucee this threw, the upload's cftry swallowed it, and every crop after the first (Twitter, Google, classic) was silently skipped (found in the 4.8 install test, 2026-10-11). A WebP copy that can't be written is skipped rather than stopping the other crops.
				try {
					imageWrite(shareImage, webpDestination, arguments.quality, true);
					fileSetAccessMode("#webpDestination#", "644");
				} catch (any cfcatch) {}
			}

		}

	} else { // if precrop

		// Handle landscape images.
		if (getImageOrientation(imagePath) eq 'landscape') {

			if (imageDebug) {
				writeDump(var=cfimageData);
				writeOutput("#getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#");
			}

			// Determine the new width
			if (imageInfo.width gte thisImageWidth) {
				newWidth = thisImageWidth;
			} else {
				newWidth = imageInfo.width;
			}

			// Determine the new height of the images while preserving the aspect ratio of 1200 x 630.
			newHeight = ratioCalculator(thisImageWidth, thisImageHeight, newWidth);

			// Create a new image
			thisImage = imageNew(imagePath);
			// Crop the image from the center (centerCrop(path, originalWidth, originalHeight, newWidth, newHeight))
			thisImage = centerCrop(imagePath, imageInfo.width, imageInfo.height, newWidth, newHeight);
			/* Ensure the destination directory exists - other Galaxie Blog installations (or a brand new
			platform folder like pinterest/classic on this one) may not have it pre-created. */
			socialMediaDestinationDir = getDirectoryFromPath(getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType));
			if (not directoryExists(socialMediaDestinationDir)) {
				cfdirectory(action="create", directory=socialMediaDestinationDir);
			}
			// Save the modified image to a file.
			cfimage(source=thisImage, action="write", destination=getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), overwrite="yes", structName="cfimageData", quality=arguments.quality);
			// And set permissions on Linux. This should set the following permissions: owner all, group read, other read
			fileSetAccessMode("#getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#", "644");
			/* Also write a webp companion, matching the master enclosure image's own jpg+webp convention - see
			the preCrop branch's own copy of this comment for why. */
			/* Guarded: WebP write support is Lucee (2.0 image extension+) and ColdFusion 2025+ only - see the
			preCrop branch's own copy of this comment for why. */
			if (application.imageEngineSupportsWebP) {
				webpDestination = reReplaceNoCase(getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), "\.[^.]+$", ".webp");
				// imageWrite with a .webp file name, not &lt;cfimage format="webp"&gt;: Lucee's cfimage tag only accepts gif, jpg, png, tiff and bmp for its format attribute even though Lucee writes WebP fine, so on Lucee this threw, the upload's cftry swallowed it, and every crop after the first (Twitter, Google, classic) was silently skipped (found in the 4.8 install test, 2026-10-11). A WebP copy that can't be written is skipped rather than stopping the other crops.
				try {
					imageWrite(thisImage, webpDestination, arguments.quality, true);
					fileSetAccessMode("#webpDestination#", "644");
				} catch (any cfcatch) {}
			}

		} else {
			// Handle portrait images

			if (imageDebug) {
				writeDump(var=cfimageData);
				writeOutput("#getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#");
			}

			// Determine the new width
			if (imageInfo.width gte thisImageWidth) {
				newWidth = thisImageWidth;
			} else {
				newWidth = imageInfo.width;
			}

			// Determine the new size of the images while preserving the aspect ratio of 1200 x 630.
			newHeight = ratioCalculator(thisImageWidth, thisImageHeight, newWidth);
			// Crop the top and bottom of the original image from the center (horizontalCrop(path, originalHeight, newHeight, newWidth).
			thisImage = horizontalCrop(imagePath, imageInfo.height, newHeight, newWidth);
			/* Ensure the destination directory exists - other Galaxie Blog installations (or a brand new
			platform folder like pinterest/classic on this one) may not have it pre-created. */
			socialMediaDestinationDir = getDirectoryFromPath(getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType));
			if (not directoryExists(socialMediaDestinationDir)) {
				cfdirectory(action="create", directory=socialMediaDestinationDir);
			}
			// Save the modified image to a file.
			cfimage(source=thisImage, action="write", destination=getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), overwrite="yes", structName="cfimageData", quality=arguments.quality);
			// And set permissions on Linux. This should set the following permissions: owner all, group read, other read
			fileSetAccessMode("#getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#", "644");
			/* Also write a webp companion, matching the master enclosure image's own jpg+webp convention - see
			the preCrop branch's own copy of this comment for why. */
			/* Guarded: WebP write support is Lucee (2.0 image extension+) and ColdFusion 2025+ only - see the
			preCrop branch's own copy of this comment for why. */
			if (application.imageEngineSupportsWebP) {
				webpDestination = reReplaceNoCase(getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), "\.[^.]+$", ".webp");
				// imageWrite with a .webp file name, not &lt;cfimage format="webp"&gt;: Lucee's cfimage tag only accepts gif, jpg, png, tiff and bmp for its format attribute even though Lucee writes WebP fine, so on Lucee this threw, the upload's cftry swallowed it, and every crop after the first (Twitter, Google, classic) was silently skipped (found in the 4.8 install test, 2026-10-11). A WebP copy that can't be written is skipped rather than stopping the other crops.
				try {
					imageWrite(thisImage, webpDestination, arguments.quality, true);
					fileSetAccessMode("#webpDestination#", "644");
				} catch (any cfcatch) {}
			}

		}

	} // if socialMediaImageType contain 'link'

	return true;

}

public string function getSocialMediaDestination(required any socialMediaImagePath hint="Specify the path of the original image.", required any socialMediaPlatform hint="Specify the social media platform.", socialMediaImageType="" hint="Required for google images as we are creating 3 types. Not used for the other social media platforms.") output="false" hint="Determines the destination to store the images for social media sharing." {

	if (arguments.socialMediaPlatform neq 'google') {
		socialMediaDestination = replaceNoCase(arguments.socialMediaImagePath, 'enclosures\', 'enclosures\' & arguments.socialMediaPlatform & '\', 'all');
	} else {
		// We either need to save the Google images to the 16_9, 4_3, or 1_1 folder.
		if (arguments.socialMediaImageType eq 'google16_9Image') {
			socialMediaDestination = replaceNoCase(arguments.socialMediaImagePath, 'enclosures\', 'enclosures\' & arguments.socialMediaPlatform & '\16_9\', 'all');
		} else if (arguments.socialMediaImageType eq 'google4_3Image') {
			socialMediaDestination = replaceNoCase(arguments.socialMediaImagePath, 'enclosures\', 'enclosures\' & arguments.socialMediaPlatform & '\4_3\', 'all');
		} else if (arguments.socialMediaImageType eq 'google1_1Image') {
			socialMediaDestination = replaceNoCase(arguments.socialMediaImagePath, 'enclosures\', 'enclosures\' & arguments.socialMediaPlatform & '\1_1\', 'all');
		}
	}

	return socialMediaDestination;
}

public numeric function ratioCalculator(required any aspectRatioWidth hint="Specify the original width of the image.", required any aspectRatioHeight hint="Specify the original height of the image.", required any newWidth hint="Specify the desired width of the new image.") output="false" hint="This is used to determine the new dimensions needed to fit a certain width while maintaining the specified aspect ratio. I am using this to determine how to resize an image to meet the aspect ratio used by varius social media sites." {

	newHeight = (arguments.aspectRatioHeight / arguments.aspectRatioWidth) * arguments.newWidth;

	return newHeight;
}

public string function centerCrop(required any imagePath hint="Provide either the full original path of the image, or the actual ColdFusion image using the newImage function.", required any originalWidth hint="Provide the original width of the image.", required any originalHeight hint="Provide the original width of the image.", required any newWidth hint="Provide the desired width of the cropped image.", required any newHeight hint="Provide the desired height of the new cropped image.") output="false" hint="Used to crop an image with a desired size that is smaller both horizontally and vertically than the original image. This will crop the image from the center." {
	// Local debugging carriage. If something goes awry, set this to true.
	debug = false;

	// This algorithm was found at https://www.raymondcamden.com/2010/02/03/Cropping-to-the-center-of-an-image
	originalImage = "#arguments.imagePath#";
	// Make a copy of the original image.
	croppedImage = imageNew(originalImage);
	// Get the coordinates. We will subtract the orinal width minus the new width to grab the center of the new image.
	xCoordinate = (originalWidth - newWidth) / 2;
	yCoordinate  = (originalHeight - newHeight) / 2;

	if (debug) {
		writeOutput('
				<b>CenterCrop:</b><br/>
				originalWidth: #originalWidth#<br/>
				originalHeight: #originalHeight#<br/>
				newWidth: #newWidth#<br/>
				newHeight: #newHeight#<br/>
				xCoordinate #xCoordinate#<br/>
				yCoordinate" #yCoordinate#<br/>
			');
	}

	/* Crop the image if the new width and height are less than or equal to the original image. Was strict "gt"
	- silently returned nothing (leaving the caller's thisImage undefined) whenever the computed target exactly
	matched the source's own native size, eg. a small same-aspect-ratio source clamped down to its own size
	rather than genuinely cropped. A no-op "crop" (0,0 offset, full original dimensions) is still a valid result
	here, not an error. */
	if (originalWidth gte newWidth and originalHeight gte newHeight) {
		imageCrop(croppedImage, xCoordinate, yCoordinate, newWidth, newHeight);
		// And return it.
		return croppedImage;
	}

}

public string function horizontalCrop(required any imagePath hint="Provide the full original path of the image.", required any originalHeight hint="Provide the original width of the image.", required any newHeight hint="Provide the desired height of the new cropped image.", required any newWidth hint="Provide the desired width of the new cropped image.") output="false" hint="Used to crop a horizontal image that has a horizontally size that is greater than the desired size of the new image. This will crop the image from the horizontal center." {
	// Local debugging carriage. If something goes awry, set this to true.
	debug = false;

	// This algorithm was found at https://www.raymondcamden.com/2010/02/03/Cropping-to-the-center-of-an-image
	originalImage = "#arguments.imagePath#";
	// Make a copy of the original image.
	croppedImage = imageNew(originalImage);
	// Get the coordinates. The x coordinate starts at 0. The image only needs to be cropped vertically.
	xCoordinate = 0;
	yCoordinate  = (originalHeight - newHeight) / 2;

	if (debug) {
		writeOutput('
				originalHeight: #originalHeight#<br/>
				newHeight: #newHeight#<br/>
				newWidth: #newWidth#<br/>
				xCoordinate #xCoordinate#<br/>
				yCoordinate" #yCoordinate#<br/>
			');
	}

	// Try to crop the image.
	try {
		// Image crop is a native ColdFusion function.
		imageCrop(croppedImage, xCoordinate, yCoordinate, newWidth, newHeight);
	} catch (any cfcatch) {
		error = "Aborted crop. Image is too small to crop.";
	}

	// And return it.
	return croppedImage;

}

public string function generateHeroArt(required numeric postId) output="false"
		hint="Deterministic per-post gradient SVG for BlogOption.NoImageFallbackMode='generated' (and as the graceful fallback for 'pool' mode when the pool carousel has no items yet). Seeded off postId alone, never the title, so the art never changes when a post is edited. Generated once and written to disk as a static .svg - every call after the first is just a fileExists() check, not a re-generation." {

	var kendoTheme = application.blog.themes.getSelectedKendoTheme();
	var destination = expandPath("#application.baseUrl#/assets/images/heroArt");
	/* 2026-10-01: the theme name is part of the cache filename (not just the postId) specifically so
	switching the site's Kendo theme naturally produces fresh on-theme art for every post instead of silently
	keeping stale colors from whatever theme was selected the first time a post's art was generated - no
	explicit cache-flush step needed, matching this project's "which cache file do I flush" being a
	recurring pain point elsewhere. Old themes' files just become harmlessly orphaned on disk. */
	/* "-v2" (2026-10-09): bumped when grey-accent themes got vivid colors (see below), so art already
	generated as a flat grey box is replaced instead of reused. Bump again whenever the art itself changes. */
	/* Shapes (11-03, owner): Blog Options can mix in round (radial) and two-glow pictures, picked from the postId like the colors,
	so a post always gets the same one. Straight ones keep their "-v2" files; the others get their own names. A sweep (conic)
	gradient isn't possible in SVG, so the mix is straight, round and two glows. */
	var shapes = structKeyExists(application, "events") ? application.events.getSetting(0, "fallbackArtShapes", "straight") : "straight";
	var shape = shapes eq "mixed" ? listGetAt("straight,round,glows", ((arguments.postId * 7) mod 3) + 1) : "straight";
	var fileSuffix = shape eq "straight" ? "-v2" : (shape eq "round" ? "-v3round" : "-v3glows");
	var filePath = destination & "/" & arguments.postId & "-" & kendoTheme & fileSuffix & ".svg";
	var publicUrl = application.baseUrl & "/assets/images/heroArt/" & arguments.postId & "-" & kendoTheme & fileSuffix & ".svg";
	var svgContent = "";
	var colorPair = "";
	var angle = 0;
	var baseHue = "";
	/* 2026-10-01: replaces the earlier fixed 8-pair palette (hardcoded hex, unrelated to the live theme)
	with blog.cfc's getRotatedThemeColors()/getComplementaryColor() - each post gets a different hue rotated
	off the theme's own accentColor (java.awt.Color's RGBtoHSB/HSBtoRGB, confirmed live via
	TestUtility.cfc's testComplementaryColors()), paired with its computed complement, so generated art now
	actually matches whichever theme is selected instead of a generic palette. */
	var rotatedColors = application.blog.themes.getRotatedThemeColors(kendoTheme=kendoTheme, count=8);

	if (fileExists(filePath)) {
		return publicUrl;
	}

	/* mode 755/644 (2026-10-09): on Linux, Lucee runs as root and some new files came out unreadable to
	Apache, which answered 403 Forbidden - two docs pages on galaxieblog.org showed a broken picture where this
	art belonged. Same fix getCachedMapThumbnail (Renderer.cfc) got for map previews. Ignored on Windows. */
	if (not directoryExists(destination)) {
		cfdirectory(action="create", directory=destination, mode="755");
	}

	baseHue = rotatedColors[(arguments.postId mod arrayLen(rotatedColors)) + 1];
	/* 2026-10-09: a theme whose accent color is grey (Uniform's is #747474) has no hue to rotate, so every post
	came out as a flat grey box, and so did its complement. For those themes, pick a vivid color per post
	instead, spread around the color wheel by the golden ratio so neighboring posts don't look alike. Still
	seeded off postId alone, so a post's art never changes when it's edited. */
	var javaColor = createObject("java", "java.awt.Color");
	var baseRgb = javaColor.decode("##" & baseHue);
	var baseHsb = javaColor.RGBtoHSB(baseRgb.getRed(), baseRgb.getGreen(), baseRgb.getBlue(), javaCast("null", ""));
	var vividHue = 0;
	if (baseHsb[2] lt 0.2) {
		vividHue = arguments.postId * 0.618033988749895;
		vividHue = vividHue - int(vividHue);
		baseHue = right("000000" & formatBaseN(bitAnd(javaColor.HSBtoRGB(javaCast("float", vividHue), javaCast("float", 0.6), javaCast("float", 0.75)), 16777215), 16), 6);
	}
	colorPair = ["##" & baseHue, "##" & application.blog.themes.getComplementaryColor(baseHue)];
	angle = (arguments.postId mod 8) * 45;

	/* 2026-10-01: gradientTransform="rotate(angle)" on the default objectBoundingBox gradient space
	rotates inside a 1x1 unit square *before* that square gets non-uniformly stretched to fit this rect's
	1200x630 (~1.9:1) aspect ratio - for several of the 8 angles that stretch squashes the visible gradient
	line almost entirely outside the box, rendering as a flat single color instead of a two-tone blend
	(confirmed live: angle 225/270 looked flat, 315 looked correct, same SVG markup before this fix, so it
	was the angle math, not the color choice). Fixed by computing the gradient line's actual endpoints in
	real pixel space (gradientUnits="userSpaceOnUse") instead of rotating in a space that gets stretched
	afterward - a line through the rect's center, long enough to clear the far corners regardless of angle. */
	var angleRadians = angle * 3.14159265358979 / 180;
	var centerX = 600;
	var centerY = 315;
	/* Half the rect's diagonal (~677) rounded up, so the line's endpoints always land outside the
	visible box no matter which angle - stop colors still read as a clean edge-to-edge blend. */
	var halfLineLength = 700;
	var lineDeltaX = cos(angleRadians) * halfLineLength;
	var lineDeltaY = sin(angleRadians) * halfLineLength;
	var gradientX1 = centerX - lineDeltaX;
	var gradientY1 = centerY - lineDeltaY;
	var gradientX2 = centerX + lineDeltaX;
	var gradientY2 = centerY + lineDeltaY;

	/* Round: one color glowing from a point (five places, by postId) into the other. Two glows: the second color as the ground,
	with the first glowing in from two opposite corners. */
	var glowSpots = [[300, 170], [900, 170], [600, 315], [260, 470], [940, 460]];
	var spot = glowSpots[(arguments.postId mod arrayLen(glowSpots)) + 1];
	var corners = (arguments.postId mod 2) eq 0 ? [[150, 120], [1050, 520]] : [[1050, 110], [160, 530]];
	if (shape eq "round") {
		savecontent variable="svgContent" { writeOutput('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 630"><defs><radialGradient id="g" gradientUnits="userSpaceOnUse" cx="#spot[1]#" cy="#spot[2]#" r="950"><stop offset="0%" stop-color="#colorPair[1]#"/><stop offset="100%" stop-color="#colorPair[2]#"/></radialGradient></defs><rect width="1200" height="630" fill="url(##g)"/></svg>'); }
	} else if (shape eq "glows") {
		savecontent variable="svgContent" { writeOutput('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 630"><defs><radialGradient id="a" gradientUnits="userSpaceOnUse" cx="#corners[1][1]#" cy="#corners[1][2]#" r="720"><stop offset="0%" stop-color="#colorPair[1]#"/><stop offset="100%" stop-color="#colorPair[1]#" stop-opacity="0"/></radialGradient><radialGradient id="b" gradientUnits="userSpaceOnUse" cx="#corners[2][1]#" cy="#corners[2][2]#" r="620"><stop offset="0%" stop-color="#colorPair[1]#" stop-opacity="0.75"/><stop offset="100%" stop-color="#colorPair[1]#" stop-opacity="0"/></radialGradient></defs><rect width="1200" height="630" fill="#colorPair[2]#"/><rect width="1200" height="630" fill="url(##a)"/><rect width="1200" height="630" fill="url(##b)"/></svg>'); }
	} else {
		savecontent variable="svgContent" { writeOutput('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1200 630"><defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="#gradientX1#" y1="#gradientY1#" x2="#gradientX2#" y2="#gradientY2#"><stop offset="0%" stop-color="#colorPair[1]#"/><stop offset="100%" stop-color="#colorPair[2]#"/></linearGradient></defs><rect width="1200" height="630" fill="url(##g)"/></svg>'); }
	}

	cffile(action="write", file=filePath, output=svgContent, addnewline="false", mode="644");
	try {
		fileSetAccessMode(filePath, "644");
	} catch (any cfcatch) {
		// Not supported on every platform (eg. Windows) - the file is still usable.
	}

	return publicUrl;

}

public struct function generateAnimationDefault(required numeric postId) output="false"
		hint="Deterministic per-post animation effect+color pick (currently Vanta.js) for
			BlogOption.NoImageFallbackMode='animation', used only when a post hasn't picked its own
			HeroAnimationEffect override and the global BlogOption.AnimationEffect default is also blank. Seeded
			off postId alone, same reasoning as generateHeroArt - never changes on an edit. Unlike
			generateHeroArt, there is nothing to pre-render/cache to disk: this is a live canvas, not a generated
			image, so this only returns which effect + which options to hand to VANTA.{effect}(...) client-side -
			see Renderer.cfc's renderHeroAnimationHtml() and head.cfm's galaxieLoader.heroAnimationEngine().
			2026-10-03: renamed from generateVantaDefault/'vanta'/HeroVantaEffect/VantaEffect while still
			dev-only/unmigrated." {

	/* TOPOLOGY dropped 2026-09-30 - throws a constructor error on init regardless of Three.js revision, a
	real upstream bug in the vanta.js library for this one effect (confirmed against multiple Three.js
	builds; matches a multi-year history of the same class of issue in the library's own GitHub issues).
	BIRDS/FOG/CLOUDS2/GLOBE added 2026-10-03 - see heroAnimationEditor.cfm's header comment for the same
	verification method and GLOBE's NET-like animation caveat. */
	var effects = ["WAVES","NET","RINGS","CLOUDS","BIRDS","FOG","CLOUDS2","GLOBE"];
	/* One curated color (or color pair, for the two-tone effects) per palette slot - same "looks good
	together" curation intent as generateHeroArt's palette, not random RGB values that can clash. */
	var palette = [
		{color: "##4facfe", backgroundColor: "##0f2027"},
		{color: "##43e97b", backgroundColor: "##1a2a3a"},
		{color: "##fa709a", backgroundColor: "##2d1b3a"},
		{color: "##30cfd0", backgroundColor: "##0b132b"},
		{color: "##a18cd1", backgroundColor: "##1e1a33"},
		{color: "##ff9a9e", backgroundColor: "##2b1b24"},
		{color: "##5ee7df", backgroundColor: "##11221f"},
		{color: "##f6d365", backgroundColor: "##2a2313"}
	];
	var chosenEffect = effects[(arguments.postId mod arrayLen(effects)) + 1];
	var chosenColors = palette[(arguments.postId mod arrayLen(palette)) + 1];
	var options = {};

	/* 2026-10-03: real, confirmed-per-effect option shapes (verified against both the vendored
	vanta.*.min.js source and the live vantajs.com customizer - an earlier guess here had WAVES taking a
	backgroundColor it doesn't support at all, and CLOUDS taking sky/cloud/sun keys that don't match this
	library's real names). WAVES only takes "color" - no background concept exists for it. RINGS takes only
	"backgroundColor" - its own ring colors are generated internally, not a settable option. CLOUDS is a
	7-color sky/sun scene that doesn't suit per-post palette variation the way a simple 2-tone background
	does, so this uses Vanta's own documented defaults directly rather than trying to derive 7 colors from a
	2-color palette slot. */
	if (chosenEffect eq "CLOUDS") {
		options = {backgroundColor: "##ffffff", skyColor: "##68b8d7", cloudColor: "##adc1de", cloudShadowColor: "##183550", sunColor: "##ff9919", sunGlareColor: "##ff6633", sunlightColor: "##ff9933"};
	} else if (chosenEffect eq "WAVES") {
		options = {color: chosenColors.color};
	} else if (chosenEffect eq "RINGS") {
		options = {backgroundColor: chosenColors.backgroundColor};
	} else if (chosenEffect eq "BIRDS") {
		/* colorMode intentionally omitted - never part of any saved/generated options struct, always
		hardcoded at the render boot script level (tailEndScripts.cfm/preview/heroAnimation.cfm) instead, same
		reasoning as heroAnimationEditor.cfm's applyEffectSpecificVantaOptions(). */
		options = {backgroundColor: "##07192f", color1: "##ff0000", color2: "##00d1ff"};
	} else if (chosenEffect eq "FOG") {
		options = {baseColor: "##ffebeb", highlightColor: "##ffc300", lowlightColor: "##2d00ff", midtoneColor: "##ff1f00"};
	} else if (chosenEffect eq "CLOUDS2") {
		/* texturePath intentionally omitted - always hardcoded to the vendored noise.png's real absolute
		URL at the render boot script level, same reasoning as colorMode above. */
		options = {backgroundColor: "##000000", cloudColor: "##334d80", lightColor: "##ffffff", skyColor: "##5ca6ca"};
	} else if (chosenEffect eq "GLOBE") {
		options = {color: chosenColors.color, color2: "##ffffff", backgroundColor: chosenColors.backgroundColor};
	} else { // NET
		options = {color: chosenColors.color, backgroundColor: chosenColors.backgroundColor};
	}

	return {effect: chosenEffect, options: options};
}

}
