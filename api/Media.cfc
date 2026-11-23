component displayName="Media" extends="ApiBase" output="false" hint="Galleries, carousels, uploads, media and enclosures, the hero picture pool, files and maps. Called by the browser (2026-11-22, split out of ProxyController.cfc)." {


	//****************************************************************************************************
	//	Gallery functions
	//****************************************************************************************************

	remote function saveGallery(
		required csrfToken="",
		action="insert" hint="Either insert or update",
		required string mediaIdList,
		required string darkTheme,
		// Note: the following arguments may be send in when saving a gallery. They are not used by this function but will cause errors after CF2023 if these are not declared
		string numGalleries="",
		string selectorId="",
		// There can be one or more gallery items. We have to declare these arguments now after 2023 (sigh)
		string mediaUrl1="",
		string mediaItemTitle1="",
		string mediaItemUrl1="",
		string mediaUrl2="",
		string mediaItemTitle2="",
		string mediaItemUrl2="",
		string mediaUrl3="",
		string mediaItemTitle3="",
		string mediaItemUrl3="",
		string mediaUrl4="",
		string mediaItemTitle4="",
		string mediaItemUrl4="",
		string mediaUrl5="",
		string mediaItemTitle5="",
		string mediaItemUrl5="",
		string mediaUrl6="",
		string mediaItemTitle6="",
		string mediaItemUrl6="",
		string mediaUrl7="",
		string mediaItemTitle7="",
		string mediaItemUrl7="",
		string mediaUrl8="",
		string mediaItemTitle8="",
		string mediaItemUrl8="",
		string mediaUrl9="",
		string mediaItemTitle9="",
		string mediaItemUrl9="",
		string mediaUrl10="",
		string mediaItemTitle10="",
		string mediaItemUrl10="",
		string mediaUrl11="",
		string mediaItemTitle11="",
		string mediaItemUrl11="",
		string mediaUrl12="",
		string mediaItemTitle12="",
		string mediaItemUrl12="",
		string mediaUrl13="",
		string mediaItemTitle13="",
		string mediaItemUrl13="",
		string mediaUrl14="",
		string mediaItemTitle14="",
		string mediaItemUrl14="",
		string mediaUrl15="",
		string mediaItemTitle15="",
		string mediaItemUrl15="",
		string mediaUrl16="",
		string mediaItemTitle16="",
		string mediaItemUrl16=""
	) output="false" returnformat="plain" hint="Saves data from the comment detail page." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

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
		secureFunction('AddPost,AssetEditor,EditComment,ReleasePost');

		// Set the default response objects.
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";
		param name="html" type="string" default="";

		if (arguments.action eq 'insert') {
			// Only admins can update this.
			if (application.Udf.isLoggedIn()) {

				// Loop through the mediaId list and validate the data
				for (i = 1; i <= listLen(arguments.mediaIdList, '_'); i++) {
					// The title and the url are coming in as a form like so: mediaItemTitle1, 2, 3, etc
					title = postedValue("mediaItemTitle#i#", arguments);
					url = postedValue("mediaItemUrl#i#", arguments);

					// Validate the data
					if (not len(title)) {
						error = true;
						errorMessage = "<li>Title is required but was not filled in</li>";
					}
				} // cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i"

				if (not error) {

					// Loop through the mediaId list
					for (i = 1; i <= listLen(arguments.mediaIdList, '_'); i++) {
						// Extract the values. The mediaIdList uses underscores as separaters.
						thisMediaId = listGetAt(mediaIdList, i, '_');
						// The title and the url are coming in as a form like so: mediaItemTitle1, 2, 3, etc
						title = postedValue("mediaItemTitle#i#", arguments);
						link = postedValue("mediaItemUrl#i#", arguments);
						// And get the media URL to construct our new HTML
						mediaUrl = postedValue("mediaUrl#i#", arguments);
						// Note: the mediaUrl is the full image that was uploaded. We also want to use the thumbnail that was created when the image was uploaded on the client side (when the user clicked on the upload button) instead. The only difference between the paths is that the image is saved into the thumbnail folder.
						mediaThumbnailUrl = replaceNoCase(mediaUrl, 'enclosures', 'enclosures/thumbnails');
						// &lt;cfoutput&gt;i: #i# mediaId: #mediaId# title: #title# link: #link#<br/>&lt;/cfoutput&gt;

						transaction {

							transaction {
								// Load the media ORM database object.
								MediaDbObj = entityLoad("Media", { MediaId = thisMediaId }, "true" );
								// Save the media title into the media table as well. We will use this as the image description
								MediaDbObj.setMediaTitle(title);
								// Save it. We're not going to set the date.
								EntitySave(MediaDbObj);
							}

							// Create a new MediaGallery and MediaGalleryItem db object. Only do this once as we don't  want to create multiple records in this table.
							if (i eq 1) {
								transaction {
									MediaGalleryDbObj = entityNew("MediaGallery");
									// Insert the new gallery name 'Gallery1, 2, 3, etc'
									MediaGalleryDbObj.setMediaGalleryName(arguments.mediaIdList);
									MediaGalleryDbObj.setDate(application.blog.blogNow());
									// Save the entity
									EntitySave(MediaGalleryDbObj);

									// Get the Id
									galleryId = MediaGalleryDbObj.getMediaGalleryId();
								}
							}

							transaction {
								// Create a new Media Gallery Item entity
								MediaGalleryItemDbObj = entityNew("MediaGalleryItem");
								// Set the mediaRef using the media db object
								MediaGalleryItemDbObj.setMediaRef(MediaDbObj);
								// And create the relationship to the media gallery object
								MediaGalleryItemDbObj.setMediaGalleryRef(MediaGalleryDbObj);
								// Save the title and the URL
								MediaGalleryItemDbObj.setMediaGalleryItemTitle(title);
								MediaGalleryItemDbObj.setMediaGalleryItemUrl(link);
								MediaGalleryItemDbObj.setDate(application.blog.blogNow());

								// Save the media gallery entity
								EntitySave(MediaGalleryItemDbObj);
							}

						}

					} // cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i"

					// Return a gallery iframe to the client.
					// Get the HTML for this gallery. We need to send in the galleryId and the number of images.
					galleryHtml = RendererObj.renderImageGalleryPreview(galleryId, listLen(arguments.mediaIdList, '_'), arguments.darkTheme);

				} // cfif not error
			} else { // cfif application.Udf.isLoggedIn()
				error = true;
				errorMessage = errorMessage & "<li>Not logged on</li>";
			} // cfif application.Udf.isLoggedIn()
		} // cfif arguments.action eq 'update'

		// Prepare the default response objects
		if (error) {
			// Set the error response
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			// If there is an error, serialize the response
			response = serializeJSON( response );
		} else {
			// Send back our html
			response = galleryHtml;
		}

		// Send the response back to the client.
		return response;

	}

	//****************************************************************************************************
	//	Carousel functions
	//****************************************************************************************************

	remote function saveCarousel(
		required csrfToken="",
		action="insert" hint="Either insert or update",
		required string mediaIdList,
		postId="" hint="Mutually exclusive with pageCollectionId",
		pageCollectionId="" hint="Pass in when this carousel is a Page Collection's hero enclosure instead of a Post's",
		required string darkTheme,
		string numGalleries="" hint="Sent by the carousel form's hidden field. Not used by saveCarousel, but it must be declared or ColdFusion rejects the call.",
		string shader="",
		string effect="",
		string selectorId="",
		string carouselFontDropdown="",
		string carouselTextShadow="" hint="none, soft, strong or glow; empty for the usual faint shadow.",
		string carouselTextShadowColor="",
		string getMediaUrl="",
		string carouselTitle1="",
		string carouselBody1="",
		string carouselFontColor1="",
		string mediaUrl1="",
		string mediaItemUrl1="",
		string carouselTitle2="",
		string carouselBody2="",
		string carouselFontColor2="",
		string mediaUrl2="",
		string mediaItemUrl2="",
		string carouselTitle3="",
		string carouselBody3="",
		string carouselFontColor3="",
		string mediaUrl3="",
		string mediaItemUrl3="",
		string carouselTitle4="",
		string carouselBody4="",
		string carouselFontColor4="",
		string mediaUrl4="",
		string mediaItemUrl4="",
		string carouselTitle5="",
		string carouselBody5="",
		string carouselFontColor5="",
		string mediaUrl5="",
		string mediaItemUrl5="",
		string carouselTitle6="",
		string carouselBody6="",
		string carouselFontColor6="",
		string mediaUrl6="",
		string mediaItemUrl6="",
		string carouselTitle7="",
		string carouselBody7="",
		string carouselFontColor7="",
		string mediaUrl7="",
		string mediaItemUrl7="",
		string carouselTitle8="",
		string carouselBody8="",
		string carouselFontColor8="",
		string mediaUrl8="",
		string mediaItemUrl8="",
		string carouselTitle9="",
		string carouselBody9="",
		string carouselFontColor9="",
		string mediaUrl9="",
		string mediaItemUrl9="",
		string carouselTitle10="",
		string carouselBody10="",
		string carouselFontColor10="",
		string mediaUrl10="",
		string mediaItemUrl10="",
		string carouselTitle11="",
		string carouselBody11="",
		string carouselFontColor11="",
		string mediaUrl11="",
		string mediaItemUrl11="",
		string carouselTitle12="",
		string carouselBody12="",
		string carouselFontColor12="",
		string mediaUrl12="",
		string mediaItemUrl12="",
		string carouselTitle13="",
		string carouselBody13="",
		string carouselFontColor13="",
		string mediaUrl13="",
		string mediaItemUrl13="",
		string carouselTitle14="",
		string carouselBody14="",
		string carouselFontColor14="",
		string mediaUrl14="",
		string mediaItemUrl14="",
		string carouselTitle15="",
		string carouselBody15="",
		string carouselFontColor15="",
		string mediaUrl15="",
		string mediaItemUrl15="",
		string carouselTitle16="",
		string carouselBody16="",
		string carouselFontColor16="",
		string mediaUrl16="",
		string mediaItemUrl16="",
		string carouselTitle17="",
		string carouselBody17="",
		string carouselFontColor17="",
		string mediaUrl17="",
		string mediaItemUrl17="",
		string carouselTitle18="",
		string carouselBody18="",
		string carouselFontColor18="",
		string mediaUrl18="",
		string mediaItemUrl18="",
		string carouselTitle19="",
		string carouselBody19="",
		string carouselFontColor19="",
		string mediaUrl19="",
		string mediaItemUrl19="",
		string carouselTitle20="",
		string carouselBody20="",
		string carouselFontColor20="",
		string mediaUrl20="",
		string mediaItemUrl20=""
	) output="false" returnformat="plain" hint="Saves carousel data." {

		param name="error" type="boolean" default="false";
		param name="errorMessage" type="string" default="";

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
		secureFunction('AddPost,AssetEditor,EditComment,ReleasePost');

		// Set the default response objects.
		response[ "success" ] = false;
		response[ "errorMessage" ] = "";
		param name="html" type="string" default="";

		if (arguments.action eq 'insert') {
			// Only admins can update this.
			if (application.Udf.isLoggedIn()) {

				if (not error) {

					// Loop through the mediaId list
					for (i = 1; i <= listLen(arguments.mediaIdList, '_'); i++) {
						// Extract the values. The mediaIdList uses underscores as separaters.
						thisMediaId = listGetAt(mediaIdList, i, '_');
						// The title, body, and the url are coming in as a form like so: mediaItemTitle1, 2, 3, etc
						title = postedValue("carouselTitle#i#", arguments);
						body = postedValue("carouselBody#i#", arguments);
						link = postedValue("mediaItemUrl#i#", arguments);
						// Font
						fontColor = postedValue("carouselFontColor#i#", arguments);
						// And get the media URL to construct our new HTML
						mediaUrl = postedValue("mediaUrl#i#", arguments);
						// Note: the mediaUrl is the full image that was uploaded. We also want to use the thumbnail that was created when the image was uploaded on the client side (when the user clicked on the upload button) instead. The only difference between the paths is that the image is saved into the thumbnail folder.
						mediaThumbnailUrl = replaceNoCase(mediaUrl, 'enclosures', 'enclosures/thumbnails');
						// &lt;cfoutput&gt;i: #i# mediaId: #mediaId# title: #title# link: #link#<br/>&lt;/cfoutput&gt;

						transaction {

							transaction {
								// Load the media ORM database object.
								MediaDbObj = entityLoad("Media", { MediaId = thisMediaId }, "true" );
								// Save the media title into the media table as well. This may not be present
								MediaDbObj.setMediaTitle(title);
								// Save it. We're not going to set the date.
								EntitySave(MediaDbObj);
							}

							// Create a new carousel and carousel db object. We also want to create a single carousel record. Only do this once as we don't want to create multiple records in this table.
							if (i eq 1) {
								transaction {
									CarouselDbObj = entityNew("Carousel");
									// Insert the new carousel name 'Gallery1, 2, 3, etc'
									CarouselDbObj.setCarouselName(arguments.mediaIdList);
									CarouselDbObj.setCarouselEffect(arguments.effect);
									CarouselDbObj.setCarouselShader(arguments.shader);
									CarouselDbObj.setCarouselTextShadow(listFind("none,soft,strong,glow", arguments.carouselTextShadow) ? arguments.carouselTextShadow : "");
									CarouselDbObj.setCarouselTextShadowColor(reFind("^##[0-9A-Fa-f]{3,8}$", arguments.carouselTextShadowColor) ? arguments.carouselTextShadowColor : "");
									CarouselDbObj.setDate(application.blog.blogNow());
									// Save the entity
									EntitySave(CarouselDbObj);

									// Get the Id
									carouselId = CarouselDbObj.getCarouselId();
								}

								// Now, assign the new carousel to the post - or the page collection, when this carousel is a Page Collection's hero enclosure instead of a Post's.
								transaction {
									if (len(arguments.postId)) {
										// Load the post entity
										PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" );

										// Set the enclosureCarousel
										PostDbObj.setEnclosureCarousel(CarouselDbObj);
										// Last hero wins (blog.cfc applyLastHeroWins): a carousel takes the place of every other hero.
										application.blog.posts.applyLastHeroWins(PostDbObj, "carousel");

										// Save it. We're not going to set the date.
										EntitySave(PostDbObj);
									} else if (len(arguments.pageCollectionId)) {
										PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" );
										PageCollectionDbObj.setEnclosureCarousel(CarouselDbObj);
										PageCollectionDbObj.setEnclosureMedia(javaCast("null",""));
										PageCollectionDbObj.setEnclosureMap(javaCast("null",""));
										EntitySave(PageCollectionDbObj);
									}
								}
								// The public collection pages are cached - clear them so the new carousel shows.
								if (len(arguments.pageCollectionId)) {
									application.blog.flushGalaxieCache('pageCollection');
								}

							} // cfif i eq 1

							transaction {
								// Load the font entity
								FontDbObj = EntityLoadByPk("Font", carouselFontDropdown);

								// Create a new Media Gallery Item entity
								CarouselItemDbObj = entityNew("CarouselItem");
								// Set the mediaRef using the media db object
								CarouselItemDbObj.setMediaRef(MediaDbObj);
								// And create the relationship to the carousel object
								CarouselItemDbObj.setCarouselRef(CarouselDbObj);
								// Save the font properties. Note: there is only one choice in the UI, however, I may add other dropdowns for each item in the future. I am keeping the font ref here instead of its logical placement in the parent carousel table.
								CarouselItemDbObj.setCarouselItemTitleFontRef(FontDbObj);
								CarouselItemDbObj.setCarouselItemTitleFontColor(fontColor);
								// Save the title, body, and the URL
								CarouselItemDbObj.setCarouselItemTitle(title);
								CarouselItemDbObj.setCarouselItemBody(body);
								CarouselItemDbObj.setCarouselItemUrl(link);
								CarouselItemDbObj.setDate(application.blog.blogNow());

								// Save the entity
								EntitySave(CarouselItemDbObj);
							}

						}

					} // cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i"

					// Return a gallery iframe to the client.
					// Get the HTML for this carousel.
					thumbnailHtml = RendererObj.renderCarouselPreview(carouselId,'postEditor');

				} // cfif not error
			} else { // cfif application.Udf.isLoggedIn()
				error = true;
				errorMessage = errorMessage & "<li>Not logged on</li>";
			} // cfif application.Udf.isLoggedIn()
		} // cfif arguments.action eq 'update'

		// Prepare the default response objects
		if (error) {
			// Set the error response
			response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			// If there is an error, serialize the response
			response = serializeJSON( response );
		} else {
			// Send back our html
			response = thumbnailHtml;
		}

		// Send the response back to the client.
		return response;

	}

	//******************************************************************************************************
	//	Hero image pool functions - the blog-wide shared photo pool for BlogOption.NoImageFallbackMode='pool'
	//	(see Renderer.cfc's getHeroFallbackHtml()). Reuses the Carousel/CarouselItem entities, same as a Post's
	//	own enclosure carousel, but owned by BlogOption instead - the admin UI for this is heroImagePool.cfm.
	//******************************************************************************************************

	remote function getHeroImagePool(
		required csrfToken=""
	) output="false" returnformat="json" hint="Returns the current hero image pool's items (empty array if no pool has been created yet), for heroImagePool.cfm's management grid." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		var poolCarouselId = application.blog.media.getHeroImagePoolCarouselId();
		var getPoolItems = [];
		if (len(poolCarouselId)) {
			getPoolItems = application.blog.media.getCarousel(poolCarouselId);
		}

		if (application.serverProduct eq 'Lucee') {
			return getPoolItems;
		} else {
			return serializeJSON(getPoolItems);
		}

	}

	remote function addHeroImagePoolItem(
		required csrfToken="",
		required numeric mediaId
	) output="false" returnformat="json" hint="Adds an already-uploaded Media (via uploadImage, called separately by the client first) to the hero image pool, creating the pool's own Carousel lazily on first use." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		var poolCarouselId = application.blog.media.getHeroImagePoolCarouselId();
		var poolCarousel = "";
		var getFont = "";
		var defaultFont = "";
		var newItem = "";
		var thisResponse = {};
		var currentPoolItems = "";
		/* Hard cap - unbounded before this, since heroImagePool.cfm's Add Photo button has no client-side limit
		of its own and this was just a plain Carousel/CarouselItem pair with no count check on insert. 75 is a
		deliberate, arbitrary ceiling (not derived from any technical constraint) - just a sane stopping point for
		a shared photo pool meant to be a curated rotation, not an unbounded media library. */
		var maxHeroImagePoolItems = 75;

		if (len(poolCarouselId)) {
			currentPoolItems = application.blog.media.getCarousel(poolCarouselId);
			if (arrayLen(currentPoolItems) gte maxHeroImagePoolItems) {
				thisResponse["success"] = false;
				thisResponse["errorMessage"] = "The hero image pool is capped at #maxHeroImagePoolItems# images. Remove one before adding another.";
				if (application.serverProduct eq 'Lucee') {
					return thisResponse;
				} else {
					return serializeJSON(thisResponse);
				}
			}
		}

		transaction {
			if (len(poolCarouselId)) {
				poolCarousel = entityLoadByPK("Carousel", poolCarouselId);
			} else {
				// Lazily create the pool's Carousel - nothing owns it (no PostRef/PageCollectionRef), it's reached only via BlogOption.HeroImagePoolCarouselRef.
				poolCarousel = entityNew("Carousel");
				poolCarousel.setCarouselName("Hero Image Pool");
				poolCarousel.setCarouselTitle("");
				poolCarousel.setCarouselEffect("");
				poolCarousel.setCarouselShader("");
				poolCarousel.setDate(application.blog.blogNow());
				entitySave(poolCarousel);
				ormFlush();
				application.BlogOptionDbObj.setHeroImagePoolCarouselRef(poolCarousel);
				entitySave(application.BlogOptionDbObj);
			}

			/* blog.cfc's getCarousel() inner-joins on CarouselItemTitleFontRef, so any item missing one is
			silently excluded from every render - title/font are otherwise meaningless here since pool items never
			show a title, so any valid Font row satisfies the join. */
			getFont = ormExecuteQuery("
				SELECT new Map (
					Font.FontId as FontId
				)
				FROM Font as Font
			");
			if (arrayLen(getFont)) {
				defaultFont = entityLoadByPK("Font", getFont[1]["FontId"]);
			}

			newItem = entityNew("CarouselItem");
			newItem.setCarouselRef(poolCarousel);
			newItem.setMediaRef(entityLoadByPK("Media", arguments.mediaId));
			if (isObject(defaultFont)) {
				newItem.setCarouselItemTitleFontRef(defaultFont);
			}
			newItem.setCarouselItemTitle("");
			newItem.setCarouselItemTitleFontColor("");
			newItem.setCarouselItemTitleFontSize("");
			newItem.setCarouselItemBody("");
			newItem.setCarouselItemBodyFontColor("");
			newItem.setCarouselItemBodyFontSize("");
			newItem.setCarouselItemUrl("");
			newItem.setDate(application.blog.blogNow());
			entitySave(newItem);
			ormFlush();
		}

		thisResponse["success"] = true;

		if (application.serverProduct eq 'Lucee') {
			return thisResponse;
		} else {
			return serializeJSON(thisResponse);
		}

	}

	remote function deleteHeroImagePoolItem(
		required csrfToken="",
		required numeric carouselItemId
	) output="false" returnformat="json" hint="Removes one item from the hero image pool." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		var poolCarouselId = application.blog.media.getHeroImagePoolCarouselId();
		var thisItem = "";
		var thisResponse = {};

		// Only allow deleting an item that actually belongs to the pool carousel - never trust a raw id from the client without checking ownership.
		if (len(poolCarouselId)) {
			thisItem = entityLoadByPK("CarouselItem", arguments.carouselItemId);
			if (isObject(thisItem) and isObject(thisItem.getCarouselRef()) and thisItem.getCarouselRef().getCarouselId() eq poolCarouselId) {
				/* Plain SQL, not entityDelete() - CarouselItem.CarouselRef declares cascade="all" back toward its
				parent Carousel (an unusual direction for cascade, normally set on the parent's one-to-many side),
				and nothing in this codebase has ever deleted a single CarouselItem before now. Verified directly:
				entityDelete() on a CarouselItem throws a Hibernate ConstraintViolationException on commit even in
				total isolation, while a plain DELETE works cleanly. */
				deleteItem = queryExecute(
					"DELETE FROM CarouselItem WHERE CarouselItemId = :carouselItemId",
					{ carouselItemId: { value: arguments.carouselItemId, cfsqltype: "cf_sql_integer" } },
					{ datasource: application.dsn }
				);
				thisResponse["success"] = true;
			} else {
				thisResponse["success"] = false;
				thisResponse["errorMessage"] = "That item does not belong to the hero image pool.";
			}
		} else {
			thisResponse["success"] = false;
			thisResponse["errorMessage"] = "There is no hero image pool yet.";
		}

		if (application.serverProduct eq 'Lucee') {
			return thisResponse;
		} else {
			return serializeJSON(thisResponse);
		}

	}

	remote function replaceEnclosureWithWebp(
		required csrfToken="",
		required numeric postId,
		file=""
	) output="false" returnformat="json" hint="Swaps a post's enclosure image for an already-converted WebP file the admin uploads directly (enclosureImageEditor.cfm), without cfimage touching it at all - for a server that can't read or write WebP through cfimage (eg CF2023, unlike the DefaultImageQuality/createSocialMediaImages() pipeline elsewhere, which needs cfimage to actually work with the format). Only Media.MediaUrl/MediaPath change - the existing thumbnail and any social-media crops are left exactly as they were generated from the original upload, since there's no way to regenerate them from a WebP source on a server that can't read one either." {

		// Verify the token
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
			abort;
		}

		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		var thisResponse = {};
		var PostDbObj = "";
		var MediaDbObj = "";
		var UploadObj = "";
		var destination = "";
		var newFileName = "";
		var newFilePath = "";
		var newFileUrl = "";
		var oldFilePath = "";

		try {
			cffile(action="uploadAll", accept="image/webp", strict="true", destination=getTempDirectory(), mode="644", nameconflict="makeunique", result="UploadObj");
		} catch (any cfcatch) {
			thisResponse["success"] = false;
			thisResponse["errorMessage"] = "Upload failed - make sure the file is a .webp image.";
			if (application.serverProduct eq 'Lucee') {
				return thisResponse;
			} else {
				return serializeJSON(thisResponse);
			}
		}

		if (not arrayLen(UploadObj) or listLast(UploadObj[1].serverFile, ".") neq "webp") {
			thisResponse["success"] = false;
			thisResponse["errorMessage"] = "That file isn't a .webp image.";
			if (application.serverProduct eq 'Lucee') {
				return thisResponse;
			} else {
				return serializeJSON(thisResponse);
			}
		}

		PostDbObj = entityLoadByPK("Post", arguments.postId);
		if (not isObject(PostDbObj) or not isObject(PostDbObj.getEnclosureMedia())) {
			cffile(action="delete", file="#UploadObj[1].serverDirectory#/#UploadObj[1].serverFile#");
			thisResponse["success"] = false;
			thisResponse["errorMessage"] = "This post has no enclosure image to swap yet - upload one normally first.";
			if (application.serverProduct eq 'Lucee') {
				return thisResponse;
			} else {
				return serializeJSON(thisResponse);
			}
		}
		MediaDbObj = PostDbObj.getEnclosureMedia();

		transaction {
			/* Same destination folder as a normal enclosure upload, keeping the current file's own base name -
			only the extension changes to .webp - so this doesn't leave a second, differently-named copy floating
			around alongside the original once the old one is cleaned up below. */
			destination = ImageObj.getImageUploadDestination('enclosure');
			oldFilePath = MediaDbObj.getMediaPath();
			newFileName = listFirst(getFileFromPath(oldFilePath), ".") & ".webp";
			newFilePath = destination & "\" & newFileName;
			newFileUrl = application.baseUrl & "/enclosures/" & newFileName;

			cffile(action="copy", source="#UploadObj[1].serverDirectory#/#UploadObj[1].serverFile#", destination=newFilePath);
			cffile(action="delete", file="#UploadObj[1].serverDirectory#/#UploadObj[1].serverFile#");

			MediaDbObj.setMediaPath(newFilePath);
			MediaDbObj.setMediaUrl(newFileUrl);
			EntitySave(MediaDbObj);

			/* Clean up the old file, but only once the new one is confirmed in place and the DB is updated - and
			only if it's genuinely a different file (a re-swap over an existing .webp would otherwise delete the file
			this just wrote). */
			if (oldFilePath neq newFilePath and fileExists(oldFilePath)) {
				cffile(action="delete", file=oldFilePath);
			}
		}

		thisResponse["success"] = true;
		thisResponse["mediaUrl"] = newFileUrl;

		if (application.serverProduct eq 'Lucee') {
			return thisResponse;
		} else {
			return serializeJSON(thisResponse);
		}

	}

	//******************************************************************************************************
	//	Media functions
	//******************************************************************************************************

	remote function uploadImage(
		required csrfToken="",
		string mediaProcessType="enclosure" hint="What media files are we processing? This string determines how to process the image. For example, with enclosures, we want to create social media sharing images for Facebook and Twitter, we are also processing images for galleries and carousels.",
		string mediaTitle="",
		// The media type determines what to do with the image. Supported types are found in the media type db table.
		string mediaType="image",
		postId="",
		// Some images may not have a comment (ie a post)
		commentId="",
		// Blog images (ie Logos, backgrounds, etc) have a themeId
		themeId="",
		// User profile images have a userId
		userId="",
		// Page Collection hero images have a pageCollectionId
		pageCollectionId="",
		// Arguments that are not sent but need to be there after the May 13th 2025 CF update
		selectorId="",
		// The image is sent as a file argument.
		file="",
		// files may be send in when uploading an image gallery
		files="",
		/* The per-upload compression slider (enclosureImageEditor.cfm), pre-filled from Blog Options' own
		DefaultImageQuality but adjustable per image. Blank when not sent (eg. every OTHER caller of this function -
		logos, backgrounds, profile pictures, theme images, etc - none of which pass this argument), in which case
		the site default is used. Only meaningful for jpg/webp - see the mime-type check below. */
		quality=""
	) output="false" returnformat="json" hint="This function uploads an image and inserts a media record into the database. If the updates were successful, it returns an empty json array." {

		// Make sure that output is turned on when debugging
		debug = false;
		// Resolve the quality to actually use once, here, rather than re-deriving it at each write site below.
		resolvedImageQuality = len(trim(arguments.quality)) ? val(arguments.quality) : application.BlogOptionDbObj.getDefaultImageQuality();
		// Save a list of actions taken
		param name="mediaActions" default="";
		// The mediaId is not returned when saving a profile image or an image used in themes (logos, etc)
		param name="mediaId" default="";
		// Image optimizations for social sharing. These should be set to true if the image is an enclosure and it is large enough to optimize.
		param name="facebookOptimized" default="false" type="boolean";
		param name="twitterOptimized" default="false" type="boolean";
		param name="googleOptimized" default="false" type="boolean";
		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Galleries and carousels are using Uppy's bundle option and sending the files all at once. The logic is different when using this pathway
		param name="usingUppyBundleOption" default="false";
		if (mediaProcessType eq 'gallery' or mediaProcessType eq 'carousel') {
			usingUppyBundleOption = true;
		}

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

		if (application.Udf.isLoggedIn()) {

			// Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/.

			/* There are three main processes here- inspecting and uploading the image(s), saving the data to the database, and returning data back to the client..
			A Upload the original image to a temp directory and check for sanity, create thumbnail and social media images for enclosures, and moving the image to the proper folder.
			B Save the image data to the database.
			C Return the data to the client. */

			// ************************************ A1 Inspect images and upload them ************************************
			// Allowed mime types.
			acceptedMimeTypes = {
				'image/jpeg': {extension: 'jpg'},
				'image/gif': {extension: 'gif'},
				'image/webp': {extension: 'webp'},
				'image/png': {extension: 'png'}
			};

			/* Reject anything over 25MB. Generous headroom for a high-resolution source photo (well past the
			1920x1440 master resolution these get cropped down to), while still ruling out someone uploading a huge
			uncompressed TIFF/BMP-style file by mistake. Checked per-file below (see the loop), after upload - cffile
			has no attribute to reject a file by size before it uploads. The CF Administrator's own Server Settings
			> Request Tuning > "Maximum size of post data" is the real first line of defense against a truly
			enormous request, and should be set there too as a blanket ceiling across every upload endpoint, not
			just this one. */
			imageMaxFileSizeBytes = 25 * 1024 * 1024;

			// ******************************* A2- Upload the image(s) to a temp directory *******************************
			// Put this in a catch block
			try {

				// Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, and we need some extra logic to differentiate them.

				// When we are uploading for the gallery or carousel, we need to make sure to upload the files sequentially and are using Uppy's bundle option which sends all of the images at once. Since we are not looping through each image individually, we need to use a query object to store the file results
				if (usingUppyBundleOption) {

					// Create a query to hold the response sent back to the client.
					responseQuery = queryNew("error,errorMessage,mediaId,location,clientFile", "bit,varchar,integer,varchar,varchar");

				} // cfif mediaProcessType eq 'gallery' or mediaProcessType eq 'carousel'

				// We are using using uploadAll for all uploads. We are using mode 644 for Linux clients to set permissions
				cffile(
					action="uploadAll",
					accept=structKeyList(acceptedMimeTypes),
					strict="true",
					destination=getTempDirectory(),
					mode = "644",
					nameconflict="overwrite",
					result="UploadObj");

				if (debug) {
					// Note: the json will be malformed when using this, but it will show you the results of the upload
					writeDump(var=UploadObj);
				}

			// **************************************** A3 Check for sanity  ****************************************
			} catch (any cfcatch) {
				// File is not written to disk if error is thrown
				// Prevent zero length files
				if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Zero length file</li>";
				// Prevent invalid file types
				} else if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>";
				// Prevent empty form field
				} else if (findNoCase( "did not contain a file.", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Empty form</li>";
				// Catch all other errors
				} else {
					error = true;
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>";
				}

				// If there is an error when using the bundled option, dump it into the result query
				if (usingUppyBundleOption) {
					queryAddRow(responseQuery);
					// Set the values
					querySetCell(responseQuery,"error",true);
					querySetCell(responseQuery,"errorMessage","#errorMessage#");
					querySetCell(responseQuery,"mediaId","");
					querySetCell(responseQuery,"location","");
				} // cfif usingUppyBundleOption
			}

			//  A4 If there are no errors, create thumbnails for enclosures, get image data, move the image to the desired destination and return the image path info
			if (not error) {

				// There can be one or more images. Loop through the image array provided by cffile
				for (image in UploadObj) {

					/* Reject an oversized image now, before it ever reaches thumbnail/social-crop generation or
					its permanent destination - delete the temp copy and report the error the same way an actual
					upload failure above does (a row in responseQuery for a gallery/carousel bundle, so the rest of
					the batch still processes; otherwise an early error return for a single-file upload). */
					if (image.fileSize gt imageMaxFileSizeBytes) {
						cffile(action="delete", file="#image.ServerDirectory#/#image.ServerFile#");
						oversizedMessage = "<li>Image is too large (" & numberFormat(image.fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is " & (imageMaxFileSizeBytes / 1024 / 1024) & "MB.</li>";
						if (usingUppyBundleOption) {
							queryAddRow(responseQuery);
							querySetCell(responseQuery,"error",true);
							querySetCell(responseQuery,"errorMessage","#oversizedMessage#");
							querySetCell(responseQuery,"mediaId","");
							querySetCell(responseQuery,"location","");
							continue;
						} else {
							response = {};
							response["errorMessage"] = "<ul>#oversizedMessage#</ul>";
							if (application.serverProduct eq 'Lucee') {
								return response;
							} else {
								return serializeJSON(response);
							}
						}
					}

					// Set our final destination. To reduce potential confilict between the image names, we are saving each type of media in its own folder
					destination = ImageObj.getImageUploadDestination(arguments.mediaProcessType);

					// Determine if the image already exists. This flag will be used to determine whether to update or insert the record into the database.
					if (fileExists(destination & image.ServerFile)) {
						imageExists = true;
					} else {
						imageExists = false;
					}

					// Create our thumbnail image (for presentation in the administrative interface). The thumbnails are created for enclosures (posts), carousels, and fancybox when creating a gallery (createThumbnail(source, fileName). We do not want to create thumbnails of smaller images, such as our Logos, user profile images, etc
					if (mediaProcessType eq 'enclosure' or mediaProcessType eq 'carousel' or mediaProcessType eq 'gallery' or mediaProcessType eq 'pageCollectionHero') {
						createThumbnail = true;
					} else {
						createThumbnail = false;
					}
					// Create the thumbnail
					if (createThumbnail) {
						thumbnail = ImageObj.createThumbnail('#image.ServerDirectory & '/' & image.ServerFile#', '#image.ServerFile#');
						if (isDefined("thumbnail")) {
							mediaActions = listAppend(mediaActions, 'Thumbnail Image');
						}
						if (debug) { writeDump(var=thumbnail); }
					}
					/* The card-sized copy for the home page and the other card lists (2026-10-31, owner: the cards showed the full-size
					upload). A post's picture, a hero cover image or a page collection's picture. */
					if (mediaProcessType eq 'enclosure' or mediaProcessType eq 'heroCoverImage' or mediaProcessType eq 'pageCollectionHero') {
						if (len(ImageObj.createCardImage(image.ServerDirectory & '/' & image.ServerFile))) {
							mediaActions = listAppend(mediaActions, 'Card Image');
						}
					}

					// Get image data.
					// Get the image height and width. Note: as a matter of principle, this should always be done after uploading the image as there may be errors and we want to extract them in the cffile logic. This also allows us to read the saved object rather than the file field name which may be different depending upon the interface.
					cfimage(
						action = "info",
						source = image.ServerDirectory & '/' & image.ServerFile,
						structname="imageInfo");

					// Determine the mime type
					mimeType = fileGetMimeType( image.ServerDirectory & '/' & image.ServerFile, true );

					// Move the file to the final destination.
					cffile(
						action="move",
						source="#image.serverDirectory#/#image.serverFile#",
						destination=destination,
						mode="644");

					/* Gallery and carousel pictures are shown at their full size (a gallery's enlarged view, every
					carousel slide), and until now they were only recompressed, never resized - a 6000px camera photo
					went to every visitor at 6000px. Scale them down so the longest side is at most 1920px, which still
					fills a large screen. Smaller pictures are left alone, and animated GIFs are skipped (a resize keeps
					only the first frame). The resized copy is written with the same quality the recompress below would
					use, so the picture is only re-encoded once. */
					imageRewritten = false;
					maxGalleryImageSide = 1920;
					if ((mediaProcessType eq 'gallery' or mediaProcessType eq 'carousel')
							and (imageInfo.width gt maxGalleryImageSide or imageInfo.height gt maxGalleryImageSide)
							and not findNoCase("gif", mimeType)) {
						try {
							resizedImage = imageRead(destination & image.serverFile);
							imageScaleToFit(resizedImage, maxGalleryImageSide, maxGalleryImageSide, "highQuality");
							// Quality only matters for lossy formats; 1 (100%) for png.
							if (findNoCase("jpg", mimeType) or findNoCase("jpeg", mimeType) or findNoCase("webp", mimeType)) {
								imageWrite(resizedImage, destination & image.serverFile, resolvedImageQuality, true);
							} else {
								imageWrite(resizedImage, destination & image.serverFile, 1, true);
							}
							// The width and height are saved with the picture below, so record the new size.
							imageInfo.width = imageGetWidth(resizedImage);
							imageInfo.height = imageGetHeight(resizedImage);
							imageRewritten = true;
							mediaActions = listAppend(mediaActions, 'Resized Image');
						} catch (any cfcatch) {
							/* Keep the original if resizing fails for any reason (eg. an engine without webp
							read/write support) - never block the upload over this. */
						}
					}

					/* Recompress in place, using the resolved quality (per-upload slider, or Blog Options' own
					default) - only for lossy formats (jpg/webp), where cfimage's own "quality" attribute actually
					does something; a no-op for png/gif source uploads (checked client-side too - see
					enclosureImageEditor.cfm - but re-checked here since this function is called by more than one
					UI path, and never for images already at 1.0/100%, which is the same thing as not recompressing
					at all. */
					if (not imageRewritten and resolvedImageQuality lt 1 and (findNoCase("jpg", mimeType) or findNoCase("jpeg", mimeType) or findNoCase("webp", mimeType))) {
						try {
							cfimage(action="write", source=destination & image.serverFile, destination=destination & image.serverFile, quality=resolvedImageQuality, overwrite="yes");
						} catch (any cfcatch) {
							/* Leave the originally-moved file as-is if recompression fails for any reason (eg.
							an older CF/Lucee version without webp write support) - never block the upload over
							this. */
						}
					}

					// Get the full path and the name of the file.
					if (mediaProcessType eq 'post') {
						imageUrl = application.baseUrl & "/enclosures/post/" & image.serverFile;
					} else if (mediaProcessType eq 'gallery') {
						imageUrl = application.baseUrl & "/enclosures/gallery/" & image.serverFile;
					} else if (mediaProcessType eq 'carousel') {
						imageUrl = application.baseUrl & "/enclosures/carousel/" & image.serverFile;
					} else if (mediaProcessType eq 'headerBackgroundImage' or mediaProcessType eq 'menuBackgroundImage') {
						imageUrl = application.baseUrl & "/images/header/" & image.serverFile;
					} else if (mediaProcessType eq 'headerBodyDividerImage') {
						imageUrl = application.baseUrl & "/images/divider/" & image.serverFile;
					} else if (mediaProcessType contains 'Background') {
						imageUrl = application.baseUrl & "/images/background/" & image.serverFile;
					} else if (mediaProcessType contains 'Logo' or mediaProcessType eq 'footerImage') {
						imageUrl = application.baseUrl & "/images/logo/" & image.serverFile;
					} else if (arguments.mediaProcessType eq 'mediaVideoCoverUrl') {
						imageUrl = application.baseUrl & "/enclosures/videos/" & image.serverFile;
					} else if (arguments.mediaProcessType eq 'heroCoverImage') {
						imageUrl = application.baseUrl & "/enclosures/" & image.serverFile;
					} else if (arguments.mediaProcessType eq 'profilePicture' or arguments.mediaProcessType eq 'userBio') {
						imageUrl = application.baseUrl & "/images/photo/" & image.serverFile;
					// Custom content types
					} else if (arguments.mediaProcessType contains 'header') {
						imageUrl = application.baseUrl & "/images/header/" & image.serverFile;
					} else if (arguments.mediaProcessType contains 'window') {
						imageUrl = application.baseUrl & "/images/windows/" & image.serverFile;
					} else if (arguments.mediaProcessType contains 'pod') {
						imageUrl = application.baseUrl & "/images/pods/" & image.serverFile;
					} else if (arguments.mediaProcessType contains 'footer') {
						imageUrl = application.baseUrl & "/images/footer/" & image.serverFile;
					} else {
						// Standard pathway
						imageUrl = application.baseUrl & "/enclosures/" & image.serverFile;
					}

					// Set the thumbnail path
					if (createThumbnail) {
						if (mediaProcessType contains 'Background') {
							imageThumbnailUrl = application.baseUrl & "/images/background/thumbnails/" & image.serverFile;
						} else {
							imageThumbnailUrl = application.baseUrl & "/enclosures/thumbnails/" & image.serverFile;
						}
					} else {
						// There is no thumbnail
						imageThumbnailUrl = '';
					}

					// A5 Create social media images for enclosures
					// When saving enclosures, create our social media sharing images
					/* 2026-10-01: also fires for heroCoverImage - this is the actual mechanism that makes a Hero
					Cover Image drive og:image/twitter:image (seoMetaTags.cfm), replacing the old per-post practice
					of hand-typing facebookImageUrlMetaData/twitterImageUrlMetaData XML Post Directives for a
					Gradient/animation post that has no real photo of its own. */
					/* A video's cover (its poster) gets the same share crops (11-05, owner): it is the post's share picture when the post
					has no Hero Cover Image (seoMetaTags.cfm). The crops go in enclosures/{platform}/videos; skipped if the server's path
					would make the crop's path the poster's own (the poster would be overwritten). */
					posterCropsSafe = arguments.mediaProcessType eq 'mediaVideoCoverUrl'
						and ImageObj.getSocialMediaDestination(destination & "\" & image.serverFile, 'facebook') neq destination & "\" & image.serverFile;
					if ((arguments.mediaProcessType eq 'enclosure' and arguments.mediaType eq 'image') or arguments.mediaProcessType eq 'heroCoverImage' or posterCropsSafe) {
						try {
							// Manipulate the image and save it in the social media sharing folders
							socialMediaImagePath = destination & "\" & image.serverFile;
							// Method: createSocialMediaImages(socialMediaImagePath, socialMediaImageType)
							// Create a social media sharing image for Facebook
							facebookSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'facebook', '', resolvedImageQuality);
							if (isDefined("facebookSharingImage")) {
								mediaActions = listAppend(mediaActions, 'Facebook Sharing Image');
								facebookOptimized = true;
							}
							if (debug) { writeDump(var=facebookSharingImage, label="facebook"); }

							// Twiter...
							twitterSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'twitter', '', resolvedImageQuality);
							if (isDefined("twitterSharingImage")) {
								mediaActions = listAppend(mediaActions, 'Twitter Sharing Image');
								twitterOptimized = true;
							}
							if (debug) { writeDump(var=twitterSharingImage); }

							// and the various formats for Google (these are also used for google search)
							google16_9SharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'google', 'google16_9Image', resolvedImageQuality);
							if (isDefined("google16_9SharingImage")) {
								mediaActions = listAppend(mediaActions, 'Google 16x9 Sharing Image');
								googleOptimized = true;
							}
							if (debug) { writeDump(var=google16_9SharingImage); }

							google4_3SharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'google', 'google4_3Image', resolvedImageQuality);
							/* 2026-10-01: fixed - was checking isDefined("google4_3Image"), a variable that's
							never actually set (createSocialMediaImages()'s 3rd argument is just an image-type label
							passed in, not an output variable name) - the real result lands in google4_3SharingImage
							above, so this always fell through silently and "Google 4x3 Sharing Image" never
							appeared in mediaActions even when the crop was generated successfully. */
							if (isDefined("google4_3SharingImage")) {
								mediaActions = listAppend(mediaActions, 'Google 4x3 Sharing Image');
								googleOptimized = true;
							}
							if (debug) { writeDump(var=google4_3SharingImage); }

							google1_1SharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'google', 'google1_1Image', resolvedImageQuality);
							// 2026-10-01: same fix as google4_3 above - was checking the wrong variable name.
							if (isDefined("google1_1SharingImage")) {
								mediaActions = listAppend(mediaActions, 'Google 1x1 Sharing Image');
								googleOptimized = true;
							}
							if (debug) { writeDump(var=google1_1SharingImage); }

							/* Pinterest - only generated when the source clears the 1000x1500 (2:3) threshold; createSocialMediaImages()
							returns false and writes nothing otherwise, since a smaller/looser crop from a landscape source doesn't fix
							the real problem (wrong shape), it just makes the same bad crop at lower resolution. */
							pinterestSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'pinterest', '', resolvedImageQuality);
							if (isDefined("pinterestSharingImage") and pinterestSharingImage) {
								mediaActions = listAppend(mediaActions, 'Pinterest Sharing Image');
								pinterestOptimized = true;
							}
							if (debug) { writeDump(var=pinterestSharingImage); }

							/* Classic GalaxieBlog 1200x900 crop - the universal fallback seoMetaTags.cfm now uses
							whenever a platform-specific crop doesn't exist for a post, instead of silently serving
							the full uncropped original. Always generated, no qualifying gate. */
							classicSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'classic', '', resolvedImageQuality);
							if (isDefined("classicSharingImage") and classicSharingImage) {
								mediaActions = listAppend(mediaActions, 'Classic GalaxieBlog 1200x900 Crop');
								classicOptimized = true;
							}
							if (debug) { writeDump(var=classicSharingImage); }

						} catch (any cfcatch) {
							errorMessage = "Error creating social media images";
						}
					} // cfif arguments.mediaProcessType eq 'enclosure'

					// B Save images to the database
					// There are three separate logical branches here: 1) update the theme setting, 2) update the video cover with an image in the database, and 3) to insert or update a media record.

					/* B1) Update the theme setting table. 5.0 (2026-10-19): the logos too (logoImage, logoImageMobile and
					defaultLogoImageForSocialMediaShare) - a logo uploaded in Theme Settings was saved as a file but never set on the
					theme, so it was gone when Theme Settings reloaded. Theme pictures are stored from /images/ on, without the blog's
					base URL (as Theme Settings' own save does); with it, a blog in a folder showed /blog/blog/images/... */
					if (arguments.mediaProcessType contains 'Background' or arguments.mediaProcessType eq 'footerImage'
							or listFindNoCase("logoImage,logoImageMobile,defaultLogoImageForSocialMediaShare", arguments.mediaProcessType)) {
						// The argument name is the media process type itself, so the arguments are passed as a collection.
						local.saveThemeArgs = {};
						local.saveThemeArgs["themeId"] = arguments.themeId;
						local.saveThemeArgs[arguments.mediaProcessType] = StringUtilsObj.setThemeFilePath(imageUrl);
						themeId = application.blog.themes.saveTheme(argumentCollection = local.saveThemeArgs);
					// B2) We only want to update the MediaVideoCoverUrl column when updating the video cover. We don't  need to insert a new media record here.
					} else if (arguments.mediaProcessType eq 'mediaVideoCoverUrl') {

						// Get the mediaId for this enclosure.
						mediaId = application.blog.media.getEnclosureMediaIdByPostId(arguments.postId);

						mediaId = application.blog.media.updateMediaRecord(
							mediaId = mediaId,
							mediaVideoCoverUrl = imageUrl
						);

					} else if (arguments.mediaProcessType eq 'profilePicture') {

						application.blog.users.saveUserProfileImage(
							userId = arguments.userId,
							profilePicture = imageUrl
						);

					// B1b) Page Collection hero image - a plain field on the PageCollection entity, same shape as the theme-background case above.
					} else if (arguments.mediaProcessType eq 'pageCollectionHero') {

						application.blog.pageCollections.savePageCollectionHeroImage(
							pageCollectionId = arguments.pageCollectionId,
							heroImageUrl = imageUrl
						);

					/* B1c) Hero Cover Image - a plain field on the Post entity, same shape as pageCollectionHero
					above - 2026-10-01. Not a Media-table record (unlike mediaVideoCoverUrl/B3 below): this is for
					a post with no real media enclosure at all (Gradient/animation/generated fallback), so there's no
					existing Media row to attach a cover to. */
					} else if (arguments.mediaProcessType eq 'heroCoverImage') {

						application.blog.posts.savePostHeroCoverImage(
							postId = arguments.postId,
							heroCoverImageUrl = imageUrl
						);

					} else {

						/* B3) Update or insert a new media record.
						Note: this must be put in a cflock otherwise the mediaid may be duplicated. */
						lock type="exclusive" timeout="15" {
							// The optional arguments are only passed when they have a value, so the arguments are passed as a collection.
							local.mediaRecordArgs = {};
							if (len(arguments.postId)) {
								local.mediaRecordArgs["postId"] = arguments.postId;
							}
							if (len(arguments.commentId)) {
								local.mediaRecordArgs["commentId"] = arguments.commentId;
							}
							if (len(arguments.pageCollectionId)) {
								local.mediaRecordArgs["pageCollectionId"] = arguments.pageCollectionId;
							}
							local.mediaRecordArgs["mediaPath"] = destination & "\" & image.serverFile;
							local.mediaRecordArgs["mediaUrl"] = imageUrl;
							local.mediaRecordArgs["MediaThumbnailUrl"] = imageThumbnailUrl;
							local.mediaRecordArgs["mediaTitle"] = arguments.mediaTitle;
							local.mediaRecordArgs["mediaType"] = arguments.mediaType;
							local.mediaRecordArgs["mimeType"] = mimeType;
							if (arguments.mediaProcessType eq 'enclosure') {
								local.mediaRecordArgs["enclosure"] = "true";
							} else {
								local.mediaRecordArgs["enclosure"] = "false";
							}
							local.mediaRecordArgs["mediaHeight"] = imageInfo.height;
							local.mediaRecordArgs["mediaWidth"] = imageInfo.width;
							local.mediaRecordArgs["mediaSize"] = image.filesize;
							local.mediaRecordArgs["facebookOptimized"] = facebookOptimized;
							local.mediaRecordArgs["twitterOptimized"] = twitterOptimized;
							local.mediaRecordArgs["googleOptimized"] = googleOptimized;
							if (imageExists) {
								// Update the record in the database
								mediaId = application.blog.media.updateMediaRecord(argumentCollection = local.mediaRecordArgs);
							} else { // cfif imageExists
								// Insert the record to the database.
								mediaId = application.blog.media.insertMediaRecord(argumentCollection = local.mediaRecordArgs);
							} // cfif imageExists
						}

						/* Keep the plain HeroImageUrl field (what every front-end template and the Page Collection
						Detail preview actually read) in sync with this Enclosure-based upload - otherwise a new hero
						image uploaded here never shows up anywhere, since HeroImageUrl is a separate field that
						nothing else in this branch touches. */
						if (len(arguments.pageCollectionId)) {
							application.blog.pageCollections.savePageCollectionHeroImage(
								pageCollectionId = arguments.pageCollectionId,
								heroImageUrl = imageUrl
							);
						}
					} // cfif arguments.mediaProcessType eq 'mediaVideoCoverUrl'

					// When using the bundled option, dump the response into the result query. We must do this for every file within the file loop
					if (usingUppyBundleOption) {
						queryAddRow(responseQuery);
						// Set the values
						querySetCell(responseQuery,"error",false);
						querySetCell(responseQuery,"errorMessage","");
						querySetCell(responseQuery,"location","#imageUrl#");
						querySetCell(responseQuery,"mediaId","#mediaId#");
						// The original file name, so the upload window can put the pictures back in the order it showed them (the server processes them in whatever order the multipart parser hands them over).
						querySetCell(responseQuery,"clientFile","#image.clientFile#");
					} // cfif usingUppyBundleOption

				} // cfloop array="#UploadObj#" item="image"

				// C Return data to the client.
				if (not usingUppyBundleOption) {
					// Create a new location struct with the new image URL, the new mediaId, and all of the actions that were taken. This is needed as we have not yet saved the comment when the image is uploaded, and we want to diaply our actions to the user on success.
					/* Note: this no longer works in CF2021 (it works in prior versions to CF11). It returns the keys in upper case:
					&lt;cfset imageUrlString = { location="#imageUrl#", mediaId="#mediaId#", mediaActions="#mediaActions#" }&gt;
					*/
					imageUrlString["location"] = "#imageUrl#";
					imageUrlString["mediaId"] = "#mediaId#";
					imageUrlString["mediaActions"] = "#mediaActions#";

					// Return the structure with the image back to the client
					// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
					if (application.serverProduct eq 'Lucee') {
						thisResponse = imageUrlString;
					} else {
						thisResponse = serializeJSON( imageUrlString );
					}

					return thisResponse;

				} // cfif usingUppyBundleOption

			} else {
				// Serialize our error list
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			}

			if (usingUppyBundleOption) {
				// Return the data as a json object.
				jsonResponse = createObject("component", application.cfJsonComponentPath).convertCfQuery2JsonStruct(
					queryObj = responseQuery,
					includeDataHandle = "false",
					dataHandleName = ""
				);
				// Return it
				return jsonResponse;
			} // cfif usingUppyBundleOption
		} else { // cfif application.Udf.isLoggedIn()
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
			// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
			if (application.serverProduct eq 'Lucee') {
				thisResponse = response;
			} else {
				thisResponse = serializeJSON( response );
			}

			return thisResponse;
		} // cfif application.Udf.isLoggedIn()

	}

	remote function uploadVideo(
		required csrfToken="",
		string mediaProcessType="enclosure" hint="What media files are we processing? This string determines how to process the image. For example, with enclosures, we want to create social media sharing images for Facebook and Twitter, however, when we process a gallery or an embedded image in a comment, we are not going to need that.",
		string mediaTitle="",
		// The media type determines what to do with the image. Supported types are found in the media type db table.
		string mediaType="largeVideo",
		postId="",
		// Some images may not have a comment (ie a post)
		commentId="",
		pageCollectionId="" hint="Pass in when this video is a Page Collection's hero enclosure instead of a Post's",
		// Uppy posts the file under this field name (see uppyVideoUpload.cfm). It is read by cffile uploadAll, not by this argument, but it must be declared or ColdFusion rejects the call.
		files="",
		// Uppy can also post these file details as form fields. They are not used here, but they must be declared or ColdFusion rejects the call.
		relativePath="",
		name="",
		type="",
		// Arguments that are not sent but need to be there after the May 13th 2025 CF update
		selectorId=""
	) output="false" returnformat="json" hint="Very similiar to the uploadImage function, but this function uploads a video and inserts a media record into the database. If the updates were successful, it returns an empty json array." {
		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Set the default response object.
		response = {};
		// Prepare the response object.
		response[ "message" ] = "";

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

		if (application.Udf.isLoggedIn()) {

			/* This is NOT visitor/user tracking - debugTrace() is a temporary, opt-in diagnostic aid, silent
			(near-zero cost no-op) unless an admin explicitly turns it on for their OWN session via
			TestUtility.cfc's setDebugTrace(), used only while actively reproducing a specific bug, then turned
			back off. It never runs for an ordinary visitor and captures nothing about them. See Udf.cfc's
			debugTrace() for the full explanation. */
			debugTraceLocal("uploadVideo:start", {mediaProcessType: arguments.mediaProcessType, mediaType: arguments.mediaType, postId: arguments.postId, commentId: arguments.commentId, pageCollectionId: arguments.pageCollectionId});

			// Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/.

			// ************************************ Error checking ************************************

			// Allowed mime types.
			acceptedMimeTypes = {
			'video/mp4': {extension: 'mp4'},
			'video/webm': {extension: 'webm'},
			'video/ogg': {extension: 'ogg'},
			'video/quicktime': {extension: 'mov'},
			'video/mpeg': {extension: 'mpg'}
			};

			/* Reject anything over 100MB. Enclosure videos are short instructional/demo clips shown at the top
			of a post, not primary video content - the biggest video ever legitimately uploaded on this site so far
			is ~16MB (weekndStarBoy1.mp4, in enclosures/videos), so 100MB leaves generous headroom for a longer or
			less-compressed clip while still ruling out someone uploading a raw/uncompressed capture or a full movie
			file by mistake. cffile has no attribute to reject a file by size before it uploads, so this check runs
			AFTER the file lands in the temp directory (see the loop below) - the CF Administrator's own Server
			Settings > Request Tuning > "Maximum size of post data" is the real first line of defense against a
			truly enormous request, and should be set there too as a blanket ceiling across every upload endpoint,
			not just this one. */
			/* Now sourced from Blog Options > Media Uploads (default 100MB) instead of a hardcoded constant, so each
		site can tune it without a code change. */
		videoMaxFileSizeBytes = application.BlogOptionDbObj.getVideoMaxFileSizeMB() * 1024 * 1024;

			// Put this in a catch block
			try {

				// Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't  use it.
				cffile(
					action="uploadAll",
					accept=structKeyList(acceptedMimeTypes),
					strict="true",
					destination=getTempDirectory(),
					mode = "644",
					nameconflict="overwrite",
					result="UploadObj");

			} catch (any cfcatch) {
				// File is not written to disk if error is thrown
				// Prevent zero length files
				if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Zero length file</li>";
				// Prevent invalid file types
				} else if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>";
				// Prevent empty form field
				} else if (findNoCase( "did not contain a file.", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Empty form</li>";
				// Catch all other errors
				} else {
					error = true;
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>";
				}
			}

			debugTraceLocal("uploadVideo:afterFileUpload", {error: error, errorMessage: errorMessage, fileCount: (isDefined("UploadObj") ? arrayLen(UploadObj) : -1)});

			// *********** If there were no errors, move the video to the desired destination  ************
			if (not error) {

				// There can be one or more videos. Loop through the video array provided by cffile
				for (video in UploadObj) {

					/* Reject an oversized video now, before it ever reaches the permanent enclosures/videos
					folder - delete the temp copy and bail out with a proper error response rather than silently
					moving/DB-recording a huge file. */
					if (video.fileSize gt videoMaxFileSizeBytes) {
						cffile(action="delete", file="#video.ServerDirectory#/#video.ServerFile#");
						response = {};
						response["errorMessage"] = "<ul><li>Video is too large (" & numberFormat(video.fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is " & (videoMaxFileSizeBytes / 1024 / 1024) & "MB.</li></ul>";
						debugTraceLocal("uploadVideo:tooLarge", {fileSize: video.fileSize, maxBytes: videoMaxFileSizeBytes});
						if (application.serverProduct eq 'Lucee') {
							return response;
						} else {
							return serializeJSON(response);
						}
					}

					// Determine the mime type
					mimeType = fileGetMimeType( video.ServerDirectory & '/' & video.ServerFile, true );

					// Set our final destination.
					destination = expandPath("#application.baseUrl#/enclosures/videos/");

					// Move the file to the final destination.
					cffile(
						action="move",
						source="#video.serverDirectory#/#video.serverFile#",
						destination=destination,
						mode="644");

					// Get the full path and the name of the file
					videoUrl = application.baseUrl & "/enclosures/videos/" & video.serverFile;

					// See if the enclosure record already exists
					if (len(arguments.postId)) {
						mediaId = application.blog.media.getPostEnclosureMediaIdByUrl(
							postId = arguments.postId,
							mediaUrl = videoUrl
						);
					} else if (len(arguments.pageCollectionId)) {
						mediaId = application.blog.media.getPageCollectionEnclosureMediaIdByUrl(
							pageCollectionId = arguments.pageCollectionId,
							mediaUrl = videoUrl
						);
					} else {
						// This is a comment. Set the mediaId to 0 to insert a new record.
						mediaId = 0;
					}

					debugTraceLocal("uploadVideo:mediaIdLookup", {existingMediaId: mediaId, videoUrl: videoUrl});

					// Insert the record to the database.
					if (mediaId eq 0) {
						// The optional arguments are only passed when they have a value, so the arguments are passed as a collection.
						local.mediaRecordArgs = {};
						if (len(arguments.postId)) {
							local.mediaRecordArgs["postId"] = arguments.postId;
						}
						if (len(arguments.commentId)) {
							local.mediaRecordArgs["commentId"] = arguments.commentId;
						}
						if (len(arguments.pageCollectionId)) {
							local.mediaRecordArgs["pageCollectionId"] = arguments.pageCollectionId;
						}
						local.mediaRecordArgs["mediaPath"] = destination & "\" & video.serverFile;
						local.mediaRecordArgs["mediaUrl"] = videoUrl;
						local.mediaRecordArgs["MediaThumbnailUrl"] = "";
						local.mediaRecordArgs["mediaTitle"] = "";
						local.mediaRecordArgs["mediaType"] = arguments.mediaType;
						local.mediaRecordArgs["mimeType"] = mimeType;
						if (arguments.mediaProcessType eq 'enclosure') {
							local.mediaRecordArgs["enclosure"] = "true";
						} else {
							local.mediaRecordArgs["enclosure"] = "false";
						}
						local.mediaRecordArgs["mediaHeight"] = "";
						local.mediaRecordArgs["mediaWidth"] = "";
						local.mediaRecordArgs["mediaSize"] = video.filesize;
						mediaId = application.blog.media.insertMediaRecord(argumentCollection = local.mediaRecordArgs);
						response[ "mediaAction" ] = "insert";
						debugTraceLocal("uploadVideo:insertMediaRecord:done", {newMediaId: mediaId, postId: arguments.postId});
					} else {
						// Update the existing record
						local.mediaRecordArgs = {};
						local.mediaRecordArgs["mediaId"] = mediaId;
						if (len(arguments.postId)) {
							local.mediaRecordArgs["postId"] = arguments.postId;
						}
						if (len(arguments.commentId)) {
							local.mediaRecordArgs["commentId"] = arguments.commentId;
						}
						if (len(arguments.pageCollectionId)) {
							local.mediaRecordArgs["pageCollectionId"] = arguments.pageCollectionId;
						}
						local.mediaRecordArgs["mediaPath"] = destination & "\" & video.serverFile;
						local.mediaRecordArgs["mediaUrl"] = videoUrl;
						local.mediaRecordArgs["MediaThumbnailUrl"] = "";
						local.mediaRecordArgs["mediaTitle"] = "";
						local.mediaRecordArgs["mediaType"] = arguments.mediaType;
						local.mediaRecordArgs["mimeType"] = mimeType;
						if (arguments.mediaProcessType eq 'enclosure') {
							local.mediaRecordArgs["enclosure"] = "true";
						} else {
							local.mediaRecordArgs["enclosure"] = "false";
						}
						local.mediaRecordArgs["mediaHeight"] = "";
						local.mediaRecordArgs["mediaWidth"] = "";
						local.mediaRecordArgs["mediaSize"] = video.filesize;
						mediaId = application.blog.media.updateMediaRecord(argumentCollection = local.mediaRecordArgs);
						response[ "mediaAction" ] = "update";
						debugTraceLocal("uploadVideo:updateMediaRecord:done", {updatedMediaId: mediaId, postId: arguments.postId});
					}

				} // cfloop array="#UploadObj#" item="video"

				// Create a new location struct with the new video URL. Also include the new mediaId. This is needed as we have not yet saved the comment when the video is uploaded.
				response[ "postId" ] = arguments.postId;
				response[ "mediaId" ] = mediaId;
				response[ "location" ] = videoUrl;
				debugTraceLocal("uploadVideo:response", response);
			} else { // cfif not error
				// Serialize our error list
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
			} // cfif not error
		} else { // cfif application.Udf.isLoggedIn()
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
		} // cfif application.Udf.isLoggedIn()

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

	remote function saveExternalMediaEnclosure(
		required csrfToken="" hint="Pass in the csrfToken",
		string mediaId="" hint="Pass in the mediaId if available.",
		required string externalUrl="" hint="What is the external URL?",
		mimeType="" hint="Pass in the mime type if available",
		postId="",
		themeId="",
		pageCollectionId="",
		mediaType="image" hint="Either image or video",
		imageType="image" hint="Used to determine the image type when updating a user profile image or a theme type image. Only used for users and themes",
		videoProvider="" hint="The video provider (i.e. Google (Google YouTube Redirect), Microsoft Stream, VideoPress, Vimeo or YouTube). In this version, we are only supporting Vimeo and YouTube, but I will add support for other video providers in the future.",
		providerVideoId="" hint="The providers video Id (i.e. the Vimeo or YouTube Id)",
		selectorId="" hint="We need to know where this request is being posted from to determine the logic as necessary.",
		// Arguments that are not used but required after the May 13th 2025 update
		invokedArguments="" hint="This is not used but required after the May 13 2025 CF update",
		template="" hint="This is not used but required after the May 13 2025 CF update"
	) output="false" returnformat="json" hint="We need to update the database when an external image is added to an enclosure. Note: this function is called whenever media is placed into the tinymce editor, even if there was just a successfull image upload. We are doing this as we don't know every event that is taking place in the image editor- there are multiple things that can happen with an image, it can be changed, a link can be made, etc. We need to check to see if the mediaId exists and see if the image is the same as the current mediaId record, if it exists, to determine whether to update the database or not. And if the image was not modified, we may not do anything at all." {

		// Default params
		param name="imageHeight" default="" type="string";
		param name="imageWidth" default="" type="string";
		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		debug = false;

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

		// &lt;cfoutput&gt;arguments.externalUrl: #arguments.externalUrl#&lt;/cfoutput&gt;

		if (application.Udf.isLoggedIn()) {

			// If the mediaId was not passed in, and we are dealing with a post (or a page collection), see if the record already exists
			if (not len(arguments.mediaId) and len(arguments.postId)) {
				arguments.mediaId = application.blog.media.getPostEnclosureMediaIdByUrl(
					postId = arguments.postId,
					mediaUrl = arguments.externalUrl
				);
			} else if (not len(arguments.mediaId) and len(arguments.pageCollectionId)) {
				arguments.mediaId = application.blog.media.getPageCollectionEnclosureMediaIdByUrl(
					pageCollectionId = arguments.pageCollectionId,
					mediaUrl = arguments.externalUrl
				);
			}

			if (len(arguments.mimeType)) {
				mimeType = arguments.mimeType;
			} else {
				// Try to get the mime type. It may not be available due to a 403 forbidden error.
				try {
					cfhttp(method="get", URL=arguments.externalUrl, result="cfhttp");
					mimeType = cfhttp.mimeType;
				} catch (any cfcatch) {
					mimeType = "";
				}
			}

			// Update the user or theme record. The selectorId for a post is 'enclosureEditor'. Profile pictures and theme oriented images Theme use the image uploader ('imageUploadEditor')
			if (arguments.selectorId neq "" and arguments.selectorId eq 'imageUploadEditor') {
				// Handle the profile picture and update the user table.
				if (imageType eq 'profilePicture') {
					userId = application.blog.users.saveUserProfileImage(
						userId = arguments.userId,
						profilePicture = arguments.externalUrl
					);
				// Page Collection hero image - a plain field on the PageCollection entity, same shape as the theme case below.
				} else if (imageType eq 'pageCollectionHero') {
					application.blog.pageCollections.savePageCollectionHeroImage(
						pageCollectionId = arguments.pageCollectionId,
						heroImageUrl = arguments.externalUrl
					);
				// All of the other images used by the imageUploadEditor are theme oriented
				} else { // cfif imageType eq 'profilePicture'
					themeId = application.blog.themes.saveThemeSettingImage(
						themeId = arguments.themeId,
						imageType = arguments.imageType,
						externalURL = arguments.externalUrl
					);
				} // cfif imageType eq 'profilePicture'

			// Update the current media record with the URL of the video cover.
			} else if (arguments.selectorId neq "" and arguments.selectorId eq 'videoCoverEditor') {
				// Get the mediaId for this enclosure.
				if (not len(arguments.mediaId)) {
					arguments.mediaId = application.blog.media.getEnclosureMediaIdByPostId(arguments.postId);
				}

				mediaId = application.blog.media.updateMediaRecord(
					postId = arguments.postId,
					mediaId = arguments.mediaId,
					mediaVideoCoverUrl = arguments.externalUrl
				);

			// Insert a new media record into the database.
			} else { // cfif arguments.selectorId and arguments.selectorId eq 'videoCoverEditor'

				// Get the mediaType by the provider argument. This will return either 'Video - YouTube URL' or 'Video - Vimeo URL' at this time
				if (len(arguments.videoProvider)) {
					mediaTypeStrId = application.blog.media.getMediaTypeByVideoProvider(
						provider = arguments.videoProvider
					);
				} else {
					mediaTypeStrId = arguments.mediaType;
				}

				// If the mediaId is present, see if the URL is different than the current URL in the media table.
				if (len(arguments.mediaId)) {

					// Get the URL if available from the media table
					mediaUrl = application.blog.media.getMediaUrlByMediaId(arguments.mediaId);

					if (debug) {
						writeOutput("Debugging:<br/>");
						writeOutput("Updating mediaId #mediaId#<br/>");
						writeOutput("arguments.videoProvider: #arguments.videoProvider#<br/>");
						writeOutput("mediaTypeStrId: #mediaTypeStrId#<br/>");
						writeOutput("mediaUrl: #mediaUrl#<br/>");
						writeOutput("externalUrl: #externalUrl#<br/>");
						writeOutput("findNoCase(mediaUrl, externalUrl): #findNoCase(externalUrl, mediaUrl)#<br/>");
					}

					// If the media record was found...
					if (len(mediaUrl)) {
						// Are the URL's the same?
						if (findNoCase(externalUrl, mediaUrl)) {
							// No need to insert a record
							insertMediaTable = false;
							// don't update the media table. It is the same URL.
							updateMediaTable = false;
						} else {
							// don't insert a record
							insertMediaTable = false;
							// Update the media table as the URL's are not the same.
							updateMediaTable = true;
						}
					} else { // cfif len(mediaUrl)
						// Insert the record
						insertMediaTable = true;
						updateMediaTable = false;
					} // cfif len(mediaUrl)

				} else { // cfif len(arguments.mediaId)

					// See if the media record exists via the externalUrl. This only occurs when the mediaId is not passed.
					arguments.mediaId = application.blog.media.getMediaIdByMediaUrl(arguments.externalUrl);

					if (len(arguments.mediaId)) {
						// Update the record
						insertMediaTable = false;
						updateMediaTable = true;
					} else {
						// Insert the record
						insertMediaTable = true;
						updateMediaTable = false;
					}

				} // cfif len(arguments.mediaId)

				if (debug) {
					writeOutput("Debugging: insertMediaTable: #insertMediaTable#<br/>");
					writeOutput("updateMediaTable: #updateMediaTable#<br/>");
				}

				// Insert the record if the mediaId was not passed in.
				if (insertMediaTable) {

					// Insert the record to the database.
					// The optional arguments are only passed when they have a value, so the arguments are passed as a collection.
					local.mediaRecordArgs = {};
					if (len(arguments.postId)) {
						local.mediaRecordArgs["postId"] = arguments.postId;
					}
					if (len(arguments.pageCollectionId)) {
						local.mediaRecordArgs["pageCollectionId"] = arguments.pageCollectionId;
					}
					local.mediaRecordArgs["mediaPath"] = "";
					local.mediaRecordArgs["mediaUrl"] = externalUrl;
					local.mediaRecordArgs["MediaThumbnailUrl"] = "";
					local.mediaRecordArgs["mediaTitle"] = "";
					local.mediaRecordArgs["mediaType"] = mediaTypeStrId;
					// The mime type may not be available
					if (len(mimeType)) {
						local.mediaRecordArgs["mimeType"] = mimeType;
					}
					// This is *not* an enlosure if it is coming from the post editor.
					if (selectorId neq 'postEditor') {
						local.mediaRecordArgs["enclosure"] = "true";
					} else {
						local.mediaRecordArgs["enclosure"] = "false";
					}
					local.mediaRecordArgs["mediaHeight"] = imageHeight;
					local.mediaRecordArgs["mediaWidth"] = imageWidth;
					local.mediaRecordArgs["mediaSize"] = "";
					local.mediaRecordArgs["providerVideoId"] = arguments.providerVideoId;
					mediaId = application.blog.media.insertMediaRecord(argumentCollection = local.mediaRecordArgs);

				} else { // cfif insertMediaTable

					if (updateMediaTable) {
						// Update the record to the database.
						// The optional arguments are only passed when they have a value, so the arguments are passed as a collection.
						local.mediaRecordArgs = {};
						if (len(arguments.postId)) {
							local.mediaRecordArgs["postId"] = arguments.postId;
						}
						if (len(arguments.pageCollectionId)) {
							local.mediaRecordArgs["pageCollectionId"] = arguments.pageCollectionId;
						}
						local.mediaRecordArgs["mediaId"] = arguments.mediaId;
						local.mediaRecordArgs["mediaPath"] = "";
						local.mediaRecordArgs["mediaUrl"] = externalUrl;
						local.mediaRecordArgs["MediaThumbnailUrl"] = "";
						local.mediaRecordArgs["mediaTitle"] = "";
						local.mediaRecordArgs["mediaType"] = mediaTypeStrId;
						// The mime type may not be available
						local.mediaRecordArgs["mimeType"] = mimeType;
						// This is *not* an enlosure if it is coming from the post editor.
						if (selectorId neq 'postEditor') {
							local.mediaRecordArgs["enclosure"] = "true";
						} else {
							local.mediaRecordArgs["enclosure"] = "false";
						}
						local.mediaRecordArgs["mediaHeight"] = imageHeight;
						local.mediaRecordArgs["mediaWidth"] = imageWidth;
						local.mediaRecordArgs["mediaSize"] = "";
						local.mediaRecordArgs["providerVideoId"] = arguments.providerVideoId;
						mediaId = application.blog.media.updateMediaRecord(argumentCollection = local.mediaRecordArgs);
					} // cfif updateMediaTable
				} // cfif insertMediaTable

				/* Same HeroImageUrl sync as uploadImage's equivalent branch, for the external-URL (paste a link)
				version of this same upload. */
				if (len(arguments.pageCollectionId) and arguments.mediaType eq 'image') {
					application.blog.pageCollections.savePageCollectionHeroImage(
						pageCollectionId = arguments.pageCollectionId,
						heroImageUrl = externalUrl
					);
				}

			} // cfif arguments.selectorId and arguments.selectorId eq 'videoCoverEditor'

		} // cfif application.Udf.isLoggedIn()

		// Prepare the response object
		response[ "postId" ] = arguments.postId;
		response[ "mediaId" ] = arguments.mediaId;
		response[ "externalUrl" ] = arguments.externalUrl;

		// Return it
		if (application.serverProduct eq 'Lucee') {
			// Do not serialize the response
			return response;
		} else {
			// Serialize the response
			serializedResponse = serializeJSON( response );
		}
	}

	remote function removeMediaEnclosure(
		required csrfToken="" hint="Pass in the csrfToken",
		postId="" hint="Mutually exclusive with pageCollectionId",
		pageCollectionId="" hint="Pass in when removing a Page Collection's hero enclosure instead of a Post's",
		/* 2026-10-16: the editor sends template=enclosureImageEditor in the address, and Adobe ColdFusion refuses an argument a remote
		function doesn't declare - so removing a picture always failed there (a JSON error in the editor). */
		template="" hint="Which window called this (not used)."
	) output="false" returnformat="json" hint="This removes any existing post (or page collection) enclosures from the database" {

		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		debug = false;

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

		// &lt;cfoutput&gt;arguments.externalUrl: #arguments.externalUrl#&lt;/cfoutput&gt;

		if (application.Udf.isLoggedIn()) {

			transaction {
				if (len(arguments.postId)) {
					// Load the entity.
					PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" );
					// Set the enclosure media ref to null
					PostDbObj.setEnclosureMedia(javaCast("null",""));
					// Save the Post.
					EntitySave(PostDbObj);
				} else if (len(arguments.pageCollectionId)) {
					PageCollectionDbObj = entityLoad("PageCollection", { pageCollectionId = arguments.pageCollectionId }, "true" );
					PageCollectionDbObj.setEnclosureMedia(javaCast("null",""));
					EntitySave(PageCollectionDbObj);
				}
			}
			// The public collection pages are cached - clear them so the removed hero doesn't keep showing.
			if (len(arguments.pageCollectionId)) {
				application.blog.flushGalaxieCache('pageCollection');
			// And a post's page and the card listings (2026-10-16): until now the removed picture kept showing on the site until the cache was refreshed.
			} else if (isValid("integer", arguments.postId)) {
				application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId));
			}

			return len(arguments.postId) ? arguments.postId : arguments.pageCollectionId;
		} else {
			return 0;
		}

	}

	//******************************************************************************************************
	//	File functions
	//******************************************************************************************************

	remote function uploadFile(
		required csrfToken="" hint="Pass in the csrfToken",
		string fileType="" hint="What files are we processing? This string determines how to process the file.",
		mediaId="",
		postId="",
		// Some images may not have a comment (ie a post)
		commentId=""
	) output="false" returnformat="json" hint="This function uploads and processes files. At the moment, it is only used for webVtt files" { // returnformat="json"

		debug = false;
		// Save a list of actions taken
		param name="fileActions" default="";

		// Error params
		param name="error" default="false" type="boolean";
		param name="errorMessage" default="" type="string";

		// Secure this function. This will abort the page and set a 403 status code if the user is not logged in
		secureFunction('AssetEditor,EditComment,EditPost,ReleasePost');

		// The same token check as the other uploads (2026-11-22).
		if ((not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))) {
			response = "Invalid token";
			if (application.serverProduct eq 'Lucee') {
				return response;
			} else {
				return serializeJSON(response);
			}
		}

		if (application.Udf.isLoggedIn()) {

			// Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/.

			// ************************************ Error checking ************************************
			if (arguments.fileType eq 'webVttFile') {
				// Allowed mime types.
				acceptedMimeTypes = {
				'text/vtt': {extension: 'vtt'}
				};
			}

			// Put this in a catch block
			try {

				// Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't use it.
				cffile(
					action="uploadAll",
					accept=structKeyList(acceptedMimeTypes),
					strict="true",
					destination=getTempDirectory(),
					nameconflict="overwrite",
					mode = "644",
					result="UploadObj");

			} catch (any cfcatch) {
				// File is not written to disk if error is thrown
				// Prevent zero length files
				if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Zero length file</li>";
				// Prevent invalid file types
				} else if (findNoCase( "No data was received in the uploaded", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>";
				// Prevent empty form field
				} else if (findNoCase( "did not contain a file.", cfcatch.message )) {
					error = true;
					errorMessage = errorMessage & "<li>Empty form</li>";
				// Catch all other errors
				} else {
					error = true;
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>";
				}
			}

			// *********** If there were no errors, move the image to the desired destination  ************
			if (not error) {

				// There can be one or more files. Loop through the image array provided by cffile
				for (file in UploadObj) {

					// Determine the mime type
					mimeType = fileGetMimeType( file.ServerDirectory & '/' & file.ServerFile, true );

					// Set our final destination.
					if (arguments.fileType eq 'webVttFile') {
						destination = expandPath("#application.baseUrl#/enclosures/videos/");
					}

					// Move the file to the final destination.
					cffile(
						action="move",
						source="#file.serverDirectory#/#file.serverFile#",
						destination=destination,
						mode="644");

					// Get the full path and the name of the file
					fileUrl = application.baseUrl & "/enclosures/videos/" & file.serverFile;
					// Get the mediaId for this enclosure.
					mediaId = application.blog.media.getEnclosureMediaIdByPostId(arguments.postId);
					// Read the file. We will pass back the WebVtt file contents back to the editor
					cffile(action="read", file=expandPath(fileUrl), variable="fileContent");

					// Update the MediaVideoVttFileUrl column in the media table with the location
					updateMedia = application.blog.media.updateMediaRecord(
						mediaId = mediaId,
						mediaVideoVttFileUrl = fileUrl
					);

				} // cfloop array="#UploadObj#" item="image"

				// Create a new location struct with the new image URL, the new mediaId, and all of the actions that were taken. This is needed as we have not yet saved the comment when the image is uploaded, and we want to diaply our actions to the user on success.
				fileUrlString = { location="#fileUrl#", mediaId="#mediaId#", fileContent="#fileContent#" };

				// Return the structure with the image back to the client
				// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
				if (application.serverProduct eq 'Lucee') {
					thisResponse = fileUrlString;
				} else {
					thisResponse = serializeJSON( fileUrlString );
				}

				return thisResponse;
			} else {
				// Serialize our error list
				response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>";
				// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
				if (application.serverProduct eq 'Lucee') {
					thisResponse = response;
				} else {
					thisResponse = serializeJSON( response );
				}

				return thisResponse;
			}
		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
			// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
			if (application.serverProduct eq 'Lucee') {
				thisResponse = response;
			} else {
				thisResponse = serializeJSON( response );
			}

			return thisResponse;
		} // cfif application.Udf.isLoggedIn()

	}

	remote function saveFile(
		required csrfToken="",
		required string file="" hint="Pass in the path to the file location",
		required fileContent="" hint="Pass in the content that will be used to generate the file",
		required string fileType="" hint="What is the file type?"
	) output="false" returnformat="json" hint="Saves a file on the server from the contents of a tinymce editor" {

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

		if (application.Udf.isLoggedIn()) {

			// Only caption files (.vtt) inside this blog's folder (2026-10-14).
			if (arguments.fileType eq 'webVtt' and lCase(listLast(arguments.file, ".")) eq "vtt" and not find("..", arguments.file)
				and left(arguments.file, len(application.baseUrl) + 1) eq application.baseUrl & "/") {
				// Load JSoup to convert the html to text
				jsoupWholeText = createObject("component", application.jsoupComponentPath).jsoupConvertHtmlToText2(
					html = arguments.fileContent
				);

				// Write the file with the new text. The new lines should be preserved
				cffile(action="write", file=expandPath(arguments.file), output=jsoupWholeText, mode="777", attributes="normal");
			}

			return true;

		}

	}

	//******************************************************************************************************
	//	Map functions
	//******************************************************************************************************

	remote function saveMap(
		required csrfToken="",
		required isEnclosure="true",
		postId="" hint="Mutually exclusive with pageCollectionId",
		pageCollectionId="" hint="Pass in when this map is a Page Collection's hero enclosure instead of a Post's",
		mapId="",
		required mapType="" hint="This is also known as the Map Style when using Azure Maps",
		required mapZoom="",
		required mapAddress="",
		required mapCoordinates="",
		// Optional args
		latitude="",
		longitude="",
		provider="Azure Maps",
		customMarker="",
		outlineMap="false"
	) output="false" returnformat="json" hint="This function saves the address and waypoints when creating a map route" { // returnformat="json"

		// Set the default response object.
		response = {};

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

		if (application.Udf.isLoggedIn()) {

			try {

				mapId = application.blog.media.saveMap(
					postId = arguments.postId,
					pageCollectionId = arguments.pageCollectionId,
					mapId = arguments.mapId,
					mapType = arguments.mapType,
					mapZoom = arguments.mapZoom,
					mapAddress = arguments.mapAddress,
					mapCoordinates = arguments.mapCoordinates,
					latitude = arguments.latitude,
					longitude = arguments.longitude,
					isEnclosure = arguments.isEnclosure,
					provider = arguments.provider,
					customMarker = arguments.customMarker,
					outlineMap = arguments.outlineMap
				);
				// The public collection pages are cached - clear them so the new map shows.
				if (len(arguments.pageCollectionId)) {
					application.blog.flushGalaxieCache('pageCollection');
				}

				// Pass back the map and post id (or page collection id)
				response[ "postId" ] = arguments.postId;
				response[ "pageCollectionId" ] = arguments.pageCollectionId;
				response[ "mapId" ] = arguments.mapId;
				response[ "success" ] = true;

			} catch (any cfcatch) {
				// Serialize our error. saveMap never sets errorMessage, so report the caught message instead of reading an undefined variable.
				// Include where the error was raised (the innermost frame) so the popup shows the exact line.
				// Some errors arrive with an empty message and no frames, so also report the type and detail, and the first few frames when there are any.
				errorLocation = "";
				for (frameIndex = 1; frameIndex <= min(3, arrayLen(cfcatch.tagContext)); frameIndex++) {
					errorLocation = errorLocation & "<li>" & cfcatch.tagContext[frameIndex].template & " line " & cfcatch.tagContext[frameIndex].line & "</li>";
				}
				response[ "errorMessage" ] = "<ul><li>Type: " & cfcatch.type & "</li><li>Message: " & cfcatch.message & "</li><li>Detail: " & cfcatch.detail & "</li>" & errorLocation & "</ul>";
				// Also write the details to the Galaxie error log so they can be read from the server, not only from the popup.
				cflog(file="galaxieBlogErrors", type="error", text="saveMap failed: #cfcatch.type# | #cfcatch.message# | #cfcatch.detail# | #errorLocation#");
			}
		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
		} // cfif application.Udf.isLoggedIn()

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

	remote function saveMapRoute(
		required csrfToken="",
		postId="" hint="Mutually exclusive with pageCollectionId",
		pageCollectionId="" hint="Pass in when this map route is a Page Collection's hero enclosure instead of a Post's",
		mapId="",
		mapRouteId="",
		isEnclosure="true",
		provider="Azure Maps",
		required locationGeoCoordinates="" hint="This is a sting that has the location, latitude and longitude separated by underscores and the rows are separated using a colon (ie Seattle_xxx_xxx:Bellevue_xxx_xxx:Denver_xxx_xxx)",
		mapZoom="",
		mapType="" hint="This is also known as the Map Style when using Azure Maps"
	) output="false" returnformat="json" hint="This function saves the address and waypoints when creating a map route" { // returnformat="json"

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

		if (application.Udf.isLoggedIn()) {

			// There is only one provider as of June 2025. Bing Maps retired...
			if (arguments.provider eq 'Azure Maps') {

				mapId = application.blog.media.saveMapRoute(
					mapId = arguments.mapId,
					mapRouteId = arguments.mapRouteId,
					postId = arguments.postId,
					pageCollectionId = arguments.pageCollectionId,
					locationGeoCoordinates = arguments.locationGeoCoordinates,
					isEnclosure = arguments.isEnclosure,
					provider = "Azure Maps",
					// The map type for map routes is 'road_shaded_relief'
					mapType = arguments.mapType,
					mapZoom = arguments.mapZoom
				);
				// The public collection pages are cached - clear them so the new route shows.
				if (len(arguments.pageCollectionId)) {
					application.blog.flushGalaxieCache('pageCollection');
				}

			} // cfif mapProvider eq 'Azure Maps'

			// Pass back the map and post id (or page collection id)
			response[ "postId" ] = arguments.postId;
			response[ "pageCollectionId" ] = arguments.pageCollectionId;
			response[ "mapId" ] = arguments.mapId;
			response[ "success" ] = true;

		} else {
			response[ "errorMessage" ] = "<ul>Not logged in</ul>";
		} // cfif application.Udf.isLoggedIn()

		// Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee.
		if (application.serverProduct eq 'Lucee') {
			thisResponse = response;
		} else {
			thisResponse = serializeJSON( response );
		}

		return thisResponse;

	}

}
