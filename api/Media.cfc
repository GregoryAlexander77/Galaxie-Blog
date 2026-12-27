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
		// An Author's own post only (2026-12-16).
		if (application.blog.users.onlyOwnPosts(sessionActor())) {
			secureMedia(arguments);
		}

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
										// Last hero wins, as on a post (2026-12-09, Heroes.cfc): a carousel takes the place of every other hero.
										application.blog.heroes.applyLastHeroWins(PageCollectionDbObj, "carousel", "pageCollection");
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

		secureFunction('AddPost,AssetEditor,EditComment,EditPost,ReleasePost');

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
		var poolBlogOption = "";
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
				// The row from this request, not the copy Application.cfc keeps between requests (2026-12-09).
				poolBlogOption = entityLoadByPK("BlogOption", application.BlogOptionDbObj.getBlogOptionId());
				poolBlogOption.setHeroImagePoolCarouselRef(poolCarousel);
				entitySave(poolBlogOption);
				application.BlogOptionDbObj = poolBlogOption;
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
		// Sent by the map cursor window, and not used.
		mapId="",
		// The image is sent as a file argument.
		file="",
		// files may be send in when uploading an image gallery
		files="",
		/* The per-upload compression slider (enclosureImageEditor.cfm), pre-filled from Blog Options' own
		DefaultImageQuality but adjustable per image. Blank when not sent (eg. every OTHER caller of this function -
		logos, backgrounds, profile pictures, theme images, etc - none of which pass this argument), in which case
		the site default is used. Only meaningful for jpg/webp - see the mime-type check below. */
		quality="",
		// The WebP copy the browser made of the picture (2026-12-03, assets/js/galaxiePictures.js). It comes in with the other files below.
		webpCopy="",
		makeWebp="" hint="1 when the browser (Safari) can't make the WebP copy, so it's made here where ColdFusion or Lucee can. Galleries and carousels send the names of those pictures, with | between them.",
		cardCopy="" hint="The same, for the front page card, where ColdFusion can't write WebP."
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
		if (arguments.mediaProcessType eq "profilePicture") {
			secureProfilePicture(arguments.userId);
		} else {
			secureMedia(arguments);
		}

		if (application.Udf.isLoggedIn()) {

			// Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/.

			/* There are three main processes here- inspecting and uploading the image(s), saving the data to the database, and returning data back to the client..
			A Upload the original image to a temp directory and check for sanity, create thumbnail and social media images for enclosures, and moving the image to the proper folder.
			B Save the image data to the database.
			C Return the data to the client. */

			// ************************************ A1 Inspect images and upload them ************************************
			// Allowed mime types.
			acceptedMimeTypes = application.blog.media.getAcceptedImageTypes();

			// Pictures over 25 MB are refused by the media service (getImageMaxFileSize).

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
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #errorText(cfcatch.message)#</li>";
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

				// The browser's WebP copies (2026-12-03) aren't pictures of their own: set them aside, by the name of the picture they belong to.
				local.webpCopies = {};
				local.cardCopies = {};
				local.uploadedPictures = [];
				for (local.upload in UploadObj) {
					if (findNoCase("--galaxie-copy.webp", local.upload.serverFile)) {
						local.webpCopies[lCase(replaceNoCase(local.upload.serverFile, "--galaxie-copy.webp", ""))] = local.upload.serverDirectory & "/" & local.upload.serverFile;
					} else if (findNoCase("--galaxie-card.webp", local.upload.serverFile)) {
						local.cardCopies[lCase(replaceNoCase(local.upload.serverFile, "--galaxie-card.webp", ""))] = local.upload.serverDirectory & "/" & local.upload.serverFile;
					} else {
						arrayAppend(local.uploadedPictures, local.upload);
					}
				}
				// Each picture is saved by the media service (2026-12-09): the same code the API uses.
				for (image in local.uploadedPictures) {
					local.pictureBaseName = reReplace(image.serverFile, "\.[^.]+$", "");
					local.saved = application.blog.media.saveImage(
						actor = sessionActor(),
						sourcePath = image.serverDirectory & "/" & image.serverFile,
						mediaProcessType = arguments.mediaProcessType,
						mediaTitle = arguments.mediaTitle,
						mediaType = arguments.mediaType,
						postId = arguments.postId,
						commentId = arguments.commentId,
						themeId = arguments.themeId,
						userId = arguments.userId,
						pageCollectionId = arguments.pageCollectionId,
						quality = arguments.quality,
						webpCopy = local.webpCopies[lCase(local.pictureBaseName)] ?: "",
						cardCopy = local.cardCopies[lCase(local.pictureBaseName)] ?: "",
						makeWebp = (arguments.makeWebp eq "1" or listFindNoCase(arguments.makeWebp, local.pictureBaseName, "|") gt 0)
					);
					if (local.saved.error) {
						// Too large: a row for a gallery or carousel, so the rest still saves; otherwise the error is the answer.
						if (usingUppyBundleOption) {
							queryAddRow(responseQuery);
							querySetCell(responseQuery,"error",true);
							querySetCell(responseQuery,"errorMessage",local.saved.errorMessage);
							querySetCell(responseQuery,"mediaId","");
							querySetCell(responseQuery,"location","");
							continue;
						}
						response = {};
						response["errorMessage"] = "<ul>#local.saved.errorMessage#</ul>";
						if (application.serverProduct eq 'Lucee') {
							return response;
						} else {
							return serializeJSON(response);
						}
					}
					imageUrl = local.saved.location;
					mediaId = local.saved.mediaId;
					mediaActions = local.saved.mediaActions;
					if (len(local.saved.errorMessage)) {
						errorMessage = local.saved.errorMessage;
					}

					// When using the bundled option, dump the response into the result query. We must do this for every file within the file loop
					if (usingUppyBundleOption) {
						queryAddRow(responseQuery);
						querySetCell(responseQuery,"error",false);
						querySetCell(responseQuery,"errorMessage","");
						querySetCell(responseQuery,"location","#imageUrl#");
						querySetCell(responseQuery,"mediaId","#mediaId#");
						// The original file name, so the upload window can put the pictures back in the order it showed them (the server processes them in whatever order the multipart parser hands them over).
						querySetCell(responseQuery,"clientFile","#image.clientFile#");
					}
				}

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
		secureMedia(arguments);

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
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #errorText(cfcatch.message)#</li>";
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
		userId="" hint="Whose profile picture it is",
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
		// The address of a profile picture (imageUploader.cfm).
		local.isProfilePicture = arguments.selectorId eq "imageUploadEditor" and arguments.imageType eq "profilePicture";
		if (local.isProfilePicture) {
			secureProfilePicture(arguments.userId);
		} else {
			secureMedia(arguments);
		}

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
			} else if (local.isProfilePicture) {
				// Not stored, so the server doesn't visit the address.
				mimeType = "";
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
		secureMedia(arguments);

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
		commentId="",
		// Sent by webVttFileUploader.cfm: files is the upload itself, which cffile reads from the form. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
		mediaProcessType="",
		files=""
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
					errorMessage = errorMessage & "<li>Unhandled File Upload Error: #errorText(cfcatch.message)#</li>";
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
		required string fileType="" hint="What is the file type?",
		string selectorId="" // Sent by webVttEditor.cfm, and not used. Adobe ColdFusion (2025 Update 2, 2023 Update 14 and later) refuses an argument that isn't declared (2026-12-27).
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
		secureMedia(arguments);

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
				response[ "errorMessage" ] = "<ul><li>Type: " & cfcatch.type & "</li><li>Message: " & errorText(cfcatch.message) & "</li><li>Detail: " & errorText(cfcatch.detail) & "</li>" & errorLocation & "</ul>";
				// Also write the details to the Galaxie error log so they can be read from the server, not only from the popup.
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "saveMap failed: #cfcatch.type# | #cfcatch.message# | #cfcatch.detail# | #errorLocation#");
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
		mapType="" hint="This is also known as the Map Style when using Azure Maps",
		string stops="" hint="What each stop is, with its place card, as JSON (2026-12-26, Journeys.cfc saveStops)"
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
		secureMedia(arguments);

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
				if (len(arguments.stops)) {
					application.blog.journeys.saveStops(mapId, arguments.stops);
				}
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

	remote any function previewJourney(
		required string csrfToken="",
		string postId="" hint="Mutually exclusive with pageCollectionId",
		string pageCollectionId="",
		string journey="" hint="The Journey window's stops and options, as JSON"
	) output="false" returnformat="json" hint="The Journey window (170, 2026-12-25): finds the road between the stops, and keeps the journey as this person's draft for the window's Preview. Nothing is saved." {
		var response = { "success": false, "message": "", "road": "", "miles": 0 };
		var checked = {};
		var road = {};
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response.message = "This window has been open too long. Please close it and open it again.";
			return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
		}
		secureHero(application.blog.heroes.ownerFromRequest(arguments));
		checked = application.blog.journeys.cleanJourney(isJSON(arguments.journey) ? deserializeJSON(arguments.journey) : {});
		if (len(checked.message)) {
			response.message = checked.message;
		} else {
			road = application.blog.journeys.findRoad(checked.journey.points, checked.journey.follow);
			response.success = road.success;
			response.message = road.message;
			if (road.success) {
				response.road = road.road;
				response.miles = road.miles;
				structAppend(checked.journey, { "road": road.road, "legs": road.legs, "miles": road.miles }, true);
				session.journeyDraft = serializeJSON(checked.journey);
			}
		}
		// Lucee serializes a string of JSON a second time.
		return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
	}

	remote any function findPlaces(
		required string csrfToken="",
		string query="",
		string countries="" hint="Two-letter codes with commas between them, or nothing for everywhere",
		string near="" hint="A latitude and longitude with a comma: the last stop"
	) output="false" returnformat="json" hint="The Journey window's place search on a blog without an Azure Maps key (2026-12-26): models/services/PlaceSearch.cfc." {
		var response = { "success": false, "places": [] };
		if (verifyCsrfToken(arguments.csrfToken)) {
			secureFunction('AssetEditor,EditPost,ReleasePost');
			response = application.blog.placeSearch.search(arguments.query, arguments.countries, arguments.near);
		}
		return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
	}

	remote any function saveMapCountries(
		string csrfToken="",
		string countries="" hint="Two-letter codes with commas between them, all for every country, or nothing for no default"
	) output="false" returnformat="json" hint="The countries the map windows search in to start with (2026-12-26, owner: Make this my default). For the whole blog." {
		var response = { "success": false, "message": "" };
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response.message = "This window has been open too long. Please close it and open it again.";
			return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
		}
		secureFunction('AssetEditor,EditPost,ReleasePost');
		if (not len(arguments.countries) or reFind("^(all|[A-Z]{2}(,[A-Z]{2}){0,59})$", arguments.countries)) {
			application.blog.getScenes().setSetting("mapSearchCountries", arguments.countries);
			response.success = true;
		} else {
			response.message = "These countries can't be saved.";
		}
		return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
	}

	remote any function journeyConnector(
		required string csrfToken="",
		string postId="" hint="Mutually exclusive with pageCollectionId",
		string pageCollectionId="",
		string fromLat="", string fromLon="", string toLat="", string toLon="",
		string places="" hint="Instead of from and to, for a road through more places: lat,lon;lat,lon, up to 25"
	) output="false" returnformat="json" hint="The Journey window's connectors and detours (2026-12-26): the road from a place on the journey to another place. Nothing is saved." {
		var response = { "success": false, "message": "", "road": "", "miles": 0, "minutes": 0 };
		var road = {};
		var through = [];
		var place = "";
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response.message = "This window has been open too long. Please close it and open it again.";
			return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
		}
		secureHero(application.blog.heroes.ownerFromRequest(arguments));
		if (not len(arguments.places)) {
			arguments.places = arguments.fromLat & "," & arguments.fromLon & ";" & arguments.toLat & "," & arguments.toLon;
		}
		for (place in listToArray(arguments.places, ";")) {
			if (listLen(place) eq 2 and isNumeric(listFirst(place)) and isNumeric(listLast(place)) and abs(listFirst(place)) lte 85 and abs(listLast(place)) lte 180) {
				arrayAppend(through, { "lat": listFirst(place), "lon": listLast(place) });
			}
		}
		if (arrayLen(through) gt 1 and arrayLen(through) lte 25) {
			road = application.blog.journeys.findRoad(through, "road");
			response.success = road.success;
			response.message = replace(road.message, ", or choose Straight lines", "");
			response.road = road.road;
			response.miles = road.miles;
			response.minutes = road.minutes ?: 0;
		}
		return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
	}

	remote any function saveJourney(
		required string csrfToken="",
		string postId="" hint="Mutually exclusive with pageCollectionId",
		string pageCollectionId="",
		string journey="" hint="The Journey window's stops and options, as JSON",
		string cardPicture="" hint="The picture of the journey for the post cards, a JPEG as a data address (2026-12-26). Blank keeps the one it has.",
		string sharePicture="" hint="The same for shared links, 1200 by 630 or larger"
	) output="false" returnformat="json" hint="The Journey window (170, 2026-12-25): makes the journey the hero of the post or the collection (models/services/Journeys.cfc)." {
		var response = { "success": false, "message": "", "mapId": 0, "miles": 0 };
		var checked = {};
		var heroOwner = application.blog.heroes.ownerFromRequest(arguments);
		if (not verifyCsrfToken(arguments.csrfToken)) {
			response.message = "This window has been open too long. Please close it and open it again.";
			return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
		}
		secureHero(heroOwner);
		checked = application.blog.journeys.cleanJourney(isJSON(arguments.journey) ? deserializeJSON(arguments.journey) : {});
		if (len(checked.message)) {
			response.message = checked.message;
		} else {
			try {
				response = application.blog.journeys.save(heroOwner, checked.journey, { "card": arguments.cardPicture, "share": arguments.sharePicture });
			} catch (any cfcatch) {
				response.message = "The journey could not be saved. The Error Log has the details.";
				cflog(file="galaxieBlogErrors", type="error", text=(request.galaxieLogSite ?: "") & "saveJourney: " & cfcatch.message & " " & (cfcatch.detail ?: ""));
			}
		}
		return application.serverProduct eq "Lucee" ? response : serializeJSON(response);
	}

}
