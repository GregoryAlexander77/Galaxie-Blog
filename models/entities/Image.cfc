component displayname="Image" hint="Cfc to convert ColdFusion objects into proper json objects." name="cfJson" {

	public string function getImageUploadDestination(required string mediaProcessType hint="The mediaProcessType is sent in every ajax request when we upload images.") output="false" hint="Provides information about an image using the built in ColdFusion cfimage function." {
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

	public string function createThumbnail(required string imagePath hint="Provide the path to the image.", required string imageName hint="The image name.") output="false" hint="Creates thumbnail images 235 width by 138. These are used in the administrative interface as well as used for gallery thumbnail images when creating a gallery." {
		debug = false;
		thumbNailWidth = "235";
		thumbNailHeight = "138";
		// Set our final destination (#application.baseUrl#\assets\enclosures\thumbnails).
		destination = expandPath("#application.baseUrl#\assets\enclosures\thumbnails");
		if (debug) {
			writeOutput("Destination:");
			writeOutput("#destination#\#arguments.imageName#");
			writeOutput("<br/>");
		}
		if (debug) {
			writeOutput("Reading image from: ");
			writeOutput("#destination#\#arguments.imagePath#");
			writeOutput("<br/>");
		}
		// Read the image to determine how to scale it
		cfimage(action="info", source=arguments.imagePath, structname="origImageInfo");
		if (debug) {
			writeDump(var=origImageInfo);
		}
		if (debug) {
			writeOutput("Original image width: ");
			writeOutput("#origImageInfo.width# height: #origImageInfo.height#");
			writeOutput("<br/>");
		}
		// Create the new image that we will be working with
		thumbnail = imageNew(arguments.imagePath);
		// If the image is twice as large as the desired thumbnail, shrink it down a bit before we crop it. Without this we will end up cropping tiny portion of the center of the image.
		if ((origImageInfo.width * 2) gte thumbNailWidth) {
			// Precrop the new image. For portrait images, we are going to resize the image to 300 pixels wide (ImageResize(image, width, height). If the height is blank it will resize the image proportionally)
			imageResize(thumbnail, 300, '');
		}
		// Read the image to determine how to scale it
		cfimage(action="info", source=thumbnail, structname="thumbnailInfo");
		if (debug) {
			writeOutput("New thumbnail (before center crop) width: ");
			writeOutput("#thumbnailInfo.width# height: #thumbnailInfo.height#");
			writeOutput("<br/>");
		}
		// Handle landscape images. Here we will determine the image ratio to determine the new height while using the known thumbnail width.
		if (getImageOrientation(imagePath) eq 'landscape') {
			// Determine the new height of the images while preserving the aspect ratio of 235 x 138.
			newHeight = ratioCalculator(thumbnailInfo.width, thumbnailInfo.height, thumbNailWidth);
			// Crop the image from the center (centerCrop(path, originalWidth, originalHeight, newWidth, newHeight))
			if (debug) {
				writeOutput("Invoking centerCrop(thumbnail, ");
				writeOutput("#thumbnailInfo.width#, #thumbnailInfo.height#, #thumbNailWidth#, #newHeight#");
				writeOutput(")<br/>");
			}
			thumbnail = centerCrop(thumbnail, thumbnailInfo.width, thumbnailInfo.height, thumbNailWidth, newHeight);
		} else {
			// Handle portrait images. Here we will determine the image ratio to determine the new width while using the known thumbnail height.
			// Determine the new height of the images while preserving the aspect ratio of 235 x 138.
			newHeight = ratioCalculator(thumbnailInfo.width, thumbnailInfo.height, thumbNailWidth);
			// Crop the top and bottom of the original image from the center (horizontalCrop(path, originalHeight, newHeight).
			if (debug) {
				writeOutput("Invoking horizontalCrop(thumbnail, ");
				writeOutput("#thumbnailInfo.height#, #thumbNailHeight#, #thumbNailWidth#");
				writeOutput(")<br/>");
			}
			thumbnail = horizontalCrop(thumbnail, thumbnailInfo.height, thumbNailHeight, thumbnailWidth);
		}
		// Save the modified image to a file.
		try {
			cfimage(source=thumbnail, action="write", destination="#destination#\#arguments.imageName#", overwrite="yes");
		} catch (any cfcatch) {
			destination = "";
			error = "Folder permissions issue";
		}
		return destination;
	}

	public any function createSocialMediaImages(required string imagePath hint="Provide the path to the image.", required string socialMediaPlatform hint="Provide the social media platform. The valid arguments are: facebook, twitter, instagram, linkedIn, and google. Logic will determine the best size for the image to fit the platform's image share specification.", string socialMediaImageType="" hint="Unless you're trying to create Google images, this argument is optional in order to over-ride the default logic and force the type of image format that you want. If you specify this argument, it will over-ride the socialMediaPlatform argument. Logic will still be used to see if the images are valid for the large image types and substitute smaller images when necessary. Valid arguments are: facebookSharedImage, facebookLinkSquareImage, facebookLinkRectangleImage, twitterInstreamImage, twitterInstreamMinimumImage, instagramImage, instagramMinimumImage, linkedInImage, linkedInMinimumImage, google16_9Image, google4_3Image, and google1_1Image. This argument must be present when creating google images.") output="false" hint="Creates images for social media sharing." {
		// Set output to true when debugging
		imageDebug = false;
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
		twitterInstreamImageWidth = 1200;
		// Used to be 1024
		twitterInstreamImageHeight = 628;
		// Used to be 512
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
		google1_1ImageWidth = 630;
		// I can't find the mimimum size other than having a certain number of pixels (minimum of 50K pixels)
		google1_1ImageHeight = 630;
		// Read the image to determine how to scale it
		cfimage(action="info", source=imagePath, structname="imageInfo");
		if (imageDebug) {
			writeOutput("Original image width: ");
			writeOutput("#imageInfo.width# height: #imageInfo.height#");
			writeOutput("<br/>");
		}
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
						} else {
							// cfif imageInfo.width gte facebookLinkRectangleImageWidth and imageInfo.height gte facebookLinkRectangleImageHeight
							// Use the facebookLinkSquareImage
							socialMediaImageType = "facebookLinkSquareImage";
						}
						// cfif imageInfo.width gte facebookLinkRectangleImageWidth and imageInfo.height gte facebookLinkRectangleImageHeight
					}
					break;
				case "twitter":
					if (imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight) {
						// Large twitter format
						socialMediaImageType = "twitterInstreamImage";
					} else {
						// cfif imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight
						// Minumum twitter format.
						socialMediaImageType = "twitterInstreamMinimumImage";
					}
					// cfif imageInfo.width gte twitterInstreamImageWidth and imageInfo.height gte twitterInstreamImageHeight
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
		}
		// Before we proceed, make one final check to see if the larger facebook or twitter images are really big and determine if we should crop them too. In my testing, I uploaded large images that were 4032 pixels in width and the center cropped image only got a tiny portion of the original image. Here we are checking to see if the image is twice as large as the final image that we want to crop to- if it is, we're going to pre-crop these large images too.
		if ((thisImageWidth * 2) gte facebookSharedImageWidth) {
			preCrop = true;
		}
		if (imageDebug) {
			writeOutput("socialMediaImageType: #socialMediaImageType# thisImageWidth: #thisImageWidth# thisImageHeight: #thisImageHeight#");
			writeOutput("<br/>");
		}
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
			} else {
				// cfif (socialMediaImageType eq 'facebookLinkRectangleImage'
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
				} else if (socialMediaImageType eq 'facebookSharedImage' or socialMediaImageType eq 'twitterInstreamImageWidth') {
					// Both the facebook and twitter large images are at 1200 wide. We need to crop it at 1500 in case if it is a portrait image
					preCropSize = 1500;
				}
				// We are going to resize the new image to the precrop size and then crop it again. I want extra space to make sure that it fits our target size. We are putting in a blank argument for the height in order to keep the aspect ratio of the original image (ImageResize(image, width, height). If the height is blank it will resize the image proportionally)
				imageResize(shareImage, preCropSize, '');
				// We know the width of the new image that was just created (250), now get its height
				shareImageHeight = imageGetHeight(shareImage);
				// Crop the resized image from the center (centerCrop(path/image, originalWidth, originalHeight, newWidth, newHeight). We don't need to determine an aspect ratio. It is a square.
				shareImage = centerCrop(shareImage, preCropSize, shareImageHeight, thisImageWidth, thisImageHeight);
			}
			// cfif (socialMediaImageType eq 'facebookLinkRectangleImage'
			// Save the modified image to a file.
			if (isDefined("shareImage")) {
				if (imageDebug) {
					writeDump(var=shareImage);
					writeOutput("
					Source: #shareImage# Destination: #getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType)#
					");
				}
				// Write the image
				cfimage(source=shareImage, action="write", destination=getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), overwrite="yes");
			}
		} else {
			// cfif precrop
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
				// Save the modified image to a file.
				cfimage(source=thisImage, action="write", destination=getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), overwrite="yes", structName="cfimageData");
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
				// Save the modified image to a file.
				cfimage(source=thisImage, action="write", destination=getSocialMediaDestination(imagePath, arguments.socialMediaPlatform, socialMediaImageType), overwrite="yes", structName="cfimageData");
			}
		}
		// cfif socialMediaImageType contain 'link'
		return true;
	}

	public string function getSocialMediaDestination(required any socialMediaImagePath hint="Specify the path of the original image.", required any socialMediaPlatform hint="Specify the social media platform.", any socialMediaImageType="" hint="Required for google images as we are creating 3 types. Not used for the other social media platforms.") output="false" hint="Determines the destination to store the images for social media sharing." {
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
			writeOutput("
				<b>CenterCrop:</b><br/>
				originalWidth: #originalWidth#<br/>
				originalHeight: #originalHeight#<br/>
				newWidth: #newWidth#<br/>
				newHeight: #newHeight#<br/>
				xCoordinate #xCoordinate#<br/> 
				yCoordinate"" #yCoordinate#<br/>
			");
		}
		// Crop the image if the new width and heighth are less than the original image.
		if (originalWidth gt newWidth and originalHeight gt newHeight) {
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
			writeOutput("
				originalHeight: #originalHeight#<br/>
				newHeight: #newHeight#<br/>
				newWidth: #newWidth#<br/>
				xCoordinate #xCoordinate#<br/> 
				yCoordinate"" #yCoordinate#<br/>
			");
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
}
