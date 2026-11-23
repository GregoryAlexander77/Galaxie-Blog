<cfcomponent displayName="Media" extends="ApiBase" output="false" hint="Galleries, carousels, uploads, media and enclosures, the hero picture pool, files and maps. Called by the browser (2026-11-22, split out of ProxyController.cfc).">


	<!---****************************************************************************************************
		Gallery functions
	******************************************************************************************************--->
				
	<cffunction name="saveGallery" access="remote" output="false" returnformat="plain" 
			hint="Saves data from the comment detail page.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="action" hint="Either insert or update" default="insert">
		<cfargument name="mediaIdList" type="string" required="true">
		<cfargument name="darkTheme" type="string" required="true">
		<!--- Note: the following arguments may be send in when saving a gallery. They are not used by this function but will cause errors after CF2023 if these are not declared --->
		<cfargument name="numGalleries" type="string" default="" required="false">
		<cfargument name="selectorId" type="string" default="" required="false">
		<!--- There can be one or more gallery items. We have to declare these arguments now after 2023 (sigh) --->
		<cfargument name="mediaUrl1" type="string" default="" required="false">
		<cfargument name="mediaItemTitle1" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl1" type="string" default="" required="false">
		<cfargument name="mediaUrl2" type="string" default="" required="false">
		<cfargument name="mediaItemTitle2" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl2" type="string" default="" required="false">
		<cfargument name="mediaUrl3" type="string" default="" required="false">
		<cfargument name="mediaItemTitle3" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl3" type="string" default="" required="false">
		<cfargument name="mediaUrl4" type="string" default="" required="false">
		<cfargument name="mediaItemTitle4" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl4" type="string" default="" required="false">
		<cfargument name="mediaUrl5" type="string" default="" required="false">
		<cfargument name="mediaItemTitle5" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl5" type="string" default="" required="false">
		<cfargument name="mediaUrl6" type="string" default="" required="false">
		<cfargument name="mediaItemTitle6" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl6" type="string" default="" required="false">
		<cfargument name="mediaUrl7" type="string" default="" required="false">
		<cfargument name="mediaItemTitle7" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl7" type="string" default="" required="false">
		<cfargument name="mediaUrl8" type="string" default="" required="false">
		<cfargument name="mediaItemTitle8" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl8" type="string" default="" required="false">
		<cfargument name="mediaUrl9" type="string" default="" required="false">
		<cfargument name="mediaItemTitle9" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl9" type="string" default="" required="false">
		<cfargument name="mediaUrl10" type="string" default="" required="false">
		<cfargument name="mediaItemTitle10" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl10" type="string" default="" required="false">
		<cfargument name="mediaUrl11" type="string" default="" required="false">
		<cfargument name="mediaItemTitle11" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl11" type="string" default="" required="false">
		<cfargument name="mediaUrl12" type="string" default="" required="false">
		<cfargument name="mediaItemTitle12" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl12" type="string" default="" required="false">
		<cfargument name="mediaUrl13" type="string" default="" required="false">
		<cfargument name="mediaItemTitle13" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl13" type="string" default="" required="false">
		<cfargument name="mediaUrl14" type="string" default="" required="false">
		<cfargument name="mediaItemTitle14" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl14" type="string" default="" required="false">
		<cfargument name="mediaUrl15" type="string" default="" required="false">
		<cfargument name="mediaItemTitle15" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl15" type="string" default="" required="false">
		<cfargument name="mediaUrl16" type="string" default="" required="false">
		<cfargument name="mediaItemTitle16" type="string" default="" required="false">	
		<cfargument name="mediaItemUrl16" type="string" default="" required="false">

		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AddPost,AssetEditor,EditComment,ReleasePost')>
		
		<!--- Set the default response objects. --->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
		<cfparam name="html" type="string" default="">
		
		<cfif arguments.action eq 'insert'>
			<!--- Only admins can update this. --->
			<cfif application.Udf.isLoggedIn()>
				
				<!--- Loop through the mediaId list and validate the data --->
				<cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i">
					<!--- The title and the url are coming in as a form like so: mediaItemTitle1, 2, 3, etc --->
					<cfset title = postedValue("mediaItemTitle#i#", arguments)>
					<cfset url = postedValue("mediaItemUrl#i#", arguments)>
				
					<!--- Validate the data --->
					<cfif not len(title)>
						<cfset error = true>
						<cfset errorMessage = "<li>Title is required but was not filled in</li>">
					</cfif>
				</cfloop><!---<cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i">--->
						
				<cfif not error>
					
					<!--- Loop through the mediaId list --->
					<cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i">
						<!--- Extract the values. The mediaIdList uses underscores as separaters. --->
						<cfset thisMediaId = listGetAt(mediaIdList, i, '_')>
						<!--- The title and the url are coming in as a form like so: mediaItemTitle1, 2, 3, etc --->
						<cfset title = postedValue("mediaItemTitle#i#", arguments)>
						<cfset link = postedValue("mediaItemUrl#i#", arguments)>
						<!--- And get the media URL to construct our new HTML --->
						<cfset mediaUrl = postedValue("mediaUrl#i#", arguments)>
						<!--- Note: the mediaUrl is the full image that was uploaded. We also want to use the thumbnail that was created when the image was uploaded on the client side (when the user clicked on the upload button) instead. The only difference between the paths is that the image is saved into the thumbnail folder.  --->
						<cfset mediaThumbnailUrl = replaceNoCase(mediaUrl, 'enclosures', 'enclosures/thumbnails')>
						<!---<cfoutput>i: #i# mediaId: #mediaId# title: #title# link: #link#<br/></cfoutput>--->
							
						<cftransaction>
							
							<cftransaction>
								<!--- Load the media ORM database object. --->
								<cfset MediaDbObj = entityLoad("Media", { MediaId = thisMediaId }, "true" )>
								<!--- Save the media title into the media table as well. We will use this as the image description --->
								<cfset MediaDbObj.setMediaTitle(title)>
								<!--- Save it. We're not going to set the date. --->
								<cfset EntitySave(MediaDbObj)>
							</cftransaction>
								
							<!--- Create a new MediaGallery and MediaGalleryItem db object. Only do this once as we don't  want to create multiple records in this table.  --->
							<cfif i eq 1>
								<cftransaction>
									<cfset MediaGalleryDbObj = entityNew("MediaGallery")>
									<!--- Insert the new gallery name 'Gallery1, 2, 3, etc' --->
									<cfset MediaGalleryDbObj.setMediaGalleryName(arguments.mediaIdList)>
									<cfset MediaGalleryDbObj.setDate(application.blog.blogNow())>
									<!---Save the entity--->
									<cfset EntitySave(MediaGalleryDbObj)>
										
									<!--- Get the Id --->
									<cfset galleryId = MediaGalleryDbObj.getMediaGalleryId()>
								</cftransaction>
							</cfif>
							
							<cftransaction>
								<!--- Create a new Media Gallery Item entity --->
								<cfset MediaGalleryItemDbObj = entityNew("MediaGalleryItem")>
								<!--- Set the mediaRef using the media db object --->
								<cfset MediaGalleryItemDbObj.setMediaRef(MediaDbObj)>
								<!---And create the relationship to the media gallery object--->
								<cfset MediaGalleryItemDbObj.setMediaGalleryRef(MediaGalleryDbObj)>
								<!--- Save the title and the URL --->
								<cfset MediaGalleryItemDbObj.setMediaGalleryItemTitle(title)>
								<cfset MediaGalleryItemDbObj.setMediaGalleryItemUrl(link)>
								<cfset MediaGalleryItemDbObj.setDate(application.blog.blogNow())>

								<!--- Save the media gallery entity --->
								<cfset EntitySave(MediaGalleryItemDbObj)>
							</cftransaction>
								
						</cftransaction>
						
					</cfloop><!---<cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i">--->
						
					<!--- Return a gallery iframe to the client.--->
					<!--- Get the HTML for this gallery. We need to send in the galleryId and the number of images. --->
					<cfset galleryHtml = RendererObj.renderImageGalleryPreview(galleryId, listLen(arguments.mediaIdList, '_'), arguments.darkTheme)>
						
				</cfif><!---<cfif not error>--->
			<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
			</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		</cfif><!---<cfif arguments.action eq 'update'>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<!--- Set the error response --->
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			<!--- If there is an error, serialize the response --->
    		<cfset response = serializeJSON( response ) />
		<cfelse>
			<!--- Send back our html --->
			<cfset response = galleryHtml>
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn response>
			
	</cffunction>
				
	<!---****************************************************************************************************
		Carousel functions
	******************************************************************************************************--->
				
	<cffunction name="saveCarousel" access="remote" output="false" returnformat="plain" 
			hint="Saves carousel data.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="action" hint="Either insert or update" default="insert">
		<cfargument name="mediaIdList" type="string" required="true">
		<cfargument name="postId" default="" required="false" hint="Mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" default="" required="false" hint="Pass in when this carousel is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="darkTheme" type="string" required="true">
		<cfargument name="numGalleries" type="string" default="" required="false" hint="Sent by the carousel form's hidden field. Not used by saveCarousel, but it must be declared or ColdFusion rejects the call.">
		<cfargument name="shader" type="string" default="" required="false">
		<cfargument name="effect" type="string" default="" required="false">
		<cfargument name="selectorId" type="string" default="" required="false">
		<cfargument name="carouselFontDropdown" type="string" default="" required="false">
		<cfargument name="carouselTextShadow" type="string" default="" required="false" hint="none, soft, strong or glow; empty for the usual faint shadow.">
		<cfargument name="carouselTextShadowColor" type="string" default="" required="false">
		<cfargument name="getMediaUrl" type="string" default="" required="false">
		<cfargument name="carouselTitle1" type="string" default="" required="false">
		<cfargument name="carouselBody1" type="string" default="" required="false">
		<cfargument name="carouselFontColor1" type="string" default="" required="false">
		<cfargument name="mediaUrl1" type="string" default="" required="false">
		<cfargument name="mediaItemUrl1" type="string" default="" required="false">
		<cfargument name="carouselTitle2" type="string" default="" required="false">
		<cfargument name="carouselBody2" type="string" default="" required="false">
		<cfargument name="carouselFontColor2" type="string" default="" required="false">
		<cfargument name="mediaUrl2" type="string" default="" required="false">
		<cfargument name="mediaItemUrl2" type="string" default="" required="false">
		<cfargument name="carouselTitle3" type="string" default="" required="false">
		<cfargument name="carouselBody3" type="string" default="" required="false">
		<cfargument name="carouselFontColor3" type="string" default="" required="false">
		<cfargument name="mediaUrl3" type="string" default="" required="false">
		<cfargument name="mediaItemUrl3" type="string" default="" required="false">
		<cfargument name="carouselTitle4" type="string" default="" required="false">
		<cfargument name="carouselBody4" type="string" default="" required="false">
		<cfargument name="carouselFontColor4" type="string" default="" required="false">
		<cfargument name="mediaUrl4" type="string" default="" required="false">
		<cfargument name="mediaItemUrl4" type="string" default="" required="false">
		<cfargument name="carouselTitle5" type="string" default="" required="false">
		<cfargument name="carouselBody5" type="string" default="" required="false">
		<cfargument name="carouselFontColor5" type="string" default="" required="false">
		<cfargument name="mediaUrl5" type="string" default="" required="false">
		<cfargument name="mediaItemUrl5" type="string" default="" required="false">
		<cfargument name="carouselTitle6" type="string" default="" required="false">
		<cfargument name="carouselBody6" type="string" default="" required="false">
		<cfargument name="carouselFontColor6" type="string" default="" required="false">
		<cfargument name="mediaUrl6" type="string" default="" required="false">
		<cfargument name="mediaItemUrl6" type="string" default="" required="false">
		<cfargument name="carouselTitle7" type="string" default="" required="false">
		<cfargument name="carouselBody7" type="string" default="" required="false">
		<cfargument name="carouselFontColor7" type="string" default="" required="false">
		<cfargument name="mediaUrl7" type="string" default="" required="false">
		<cfargument name="mediaItemUrl7" type="string" default="" required="false">
		<cfargument name="carouselTitle8" type="string" default="" required="false">
		<cfargument name="carouselBody8" type="string" default="" required="false">
		<cfargument name="carouselFontColor8" type="string" default="" required="false">
		<cfargument name="mediaUrl8" type="string" default="" required="false">
		<cfargument name="mediaItemUrl8" type="string" default="" required="false">
		<cfargument name="carouselTitle9" type="string" default="" required="false">
		<cfargument name="carouselBody9" type="string" default="" required="false">
		<cfargument name="carouselFontColor9" type="string" default="" required="false">
		<cfargument name="mediaUrl9" type="string" default="" required="false">
		<cfargument name="mediaItemUrl9" type="string" default="" required="false">
		<cfargument name="carouselTitle10" type="string" default="" required="false">
		<cfargument name="carouselBody10" type="string" default="" required="false">
		<cfargument name="carouselFontColor10" type="string" default="" required="false">
		<cfargument name="mediaUrl10" type="string" default="" required="false">
		<cfargument name="mediaItemUrl10" type="string" default="" required="false">
		<cfargument name="carouselTitle11" type="string" default="" required="false">
		<cfargument name="carouselBody11" type="string" default="" required="false">
		<cfargument name="carouselFontColor11" type="string" default="" required="false">
		<cfargument name="mediaUrl11" type="string" default="" required="false">
		<cfargument name="mediaItemUrl11" type="string" default="" required="false">
		<cfargument name="carouselTitle12" type="string" default="" required="false">
		<cfargument name="carouselBody12" type="string" default="" required="false">
		<cfargument name="carouselFontColor12" type="string" default="" required="false">
		<cfargument name="mediaUrl12" type="string" default="" required="false">
		<cfargument name="mediaItemUrl12" type="string" default="" required="false">
		<cfargument name="carouselTitle13" type="string" default="" required="false">
		<cfargument name="carouselBody13" type="string" default="" required="false">
		<cfargument name="carouselFontColor13" type="string" default="" required="false">
		<cfargument name="mediaUrl13" type="string" default="" required="false">
		<cfargument name="mediaItemUrl13" type="string" default="" required="false">
		<cfargument name="carouselTitle14" type="string" default="" required="false">
		<cfargument name="carouselBody14" type="string" default="" required="false">
		<cfargument name="carouselFontColor14" type="string" default="" required="false">
		<cfargument name="mediaUrl14" type="string" default="" required="false">
		<cfargument name="mediaItemUrl14" type="string" default="" required="false">
		<cfargument name="carouselTitle15" type="string" default="" required="false">
		<cfargument name="carouselBody15" type="string" default="" required="false">
		<cfargument name="carouselFontColor15" type="string" default="" required="false">
		<cfargument name="mediaUrl15" type="string" default="" required="false">
		<cfargument name="mediaItemUrl15" type="string" default="" required="false">
		<cfargument name="carouselTitle16" type="string" default="" required="false">
		<cfargument name="carouselBody16" type="string" default="" required="false">
		<cfargument name="carouselFontColor16" type="string" default="" required="false">
		<cfargument name="mediaUrl16" type="string" default="" required="false">
		<cfargument name="mediaItemUrl16" type="string" default="" required="false">
		<cfargument name="carouselTitle17" type="string" default="" required="false">
		<cfargument name="carouselBody17" type="string" default="" required="false">
		<cfargument name="carouselFontColor17" type="string" default="" required="false">
		<cfargument name="mediaUrl17" type="string" default="" required="false">
		<cfargument name="mediaItemUrl17" type="string" default="" required="false">
		<cfargument name="carouselTitle18" type="string" default="" required="false">
		<cfargument name="carouselBody18" type="string" default="" required="false">
		<cfargument name="carouselFontColor18" type="string" default="" required="false">
		<cfargument name="mediaUrl18" type="string" default="" required="false">
		<cfargument name="mediaItemUrl18" type="string" default="" required="false">
		<cfargument name="carouselTitle19" type="string" default="" required="false">
		<cfargument name="carouselBody19" type="string" default="" required="false">
		<cfargument name="carouselFontColor19" type="string" default="" required="false">
		<cfargument name="mediaUrl19" type="string" default="" required="false">
		<cfargument name="mediaItemUrl19" type="string" default="" required="false">
		<cfargument name="carouselTitle20" type="string" default="" required="false">
		<cfargument name="carouselBody20" type="string" default="" required="false">
		<cfargument name="carouselFontColor20" type="string" default="" required="false">
		<cfargument name="mediaUrl20" type="string" default="" required="false">
		<cfargument name="mediaItemUrl20" type="string" default="" required="false">

		<cfparam name="error" type="boolean" default="false">
		<cfparam name="errorMessage" type="string" default="">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AddPost,AssetEditor,EditComment,ReleasePost')>
		
		<!---Set the default response objects.--->
  		<cfset response[ "success" ] = false />
    	<cfset response[ "errorMessage" ] = "" />
		<cfparam name="html" type="string" default="">
		
		<cfif arguments.action eq 'insert'>
			<!--- Only admins can update this. --->
			<cfif application.Udf.isLoggedIn()>
						
				<cfif not error>
					
					<!--- Loop through the mediaId list --->
					<cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i">
						<!--- Extract the values. The mediaIdList uses underscores as separaters. --->
						<cfset thisMediaId = listGetAt(mediaIdList, i, '_')>
						<!--- The title, body, and the url are coming in as a form like so: mediaItemTitle1, 2, 3, etc --->
						<cfset title = postedValue("carouselTitle#i#", arguments)>
						<cfset body = postedValue("carouselBody#i#", arguments)>
						<cfset link = postedValue("mediaItemUrl#i#", arguments)>
						<!--- Font --->
						<cfset fontColor = postedValue("carouselFontColor#i#", arguments)>
						<!--- And get the media URL to construct our new HTML --->
						<cfset mediaUrl = postedValue("mediaUrl#i#", arguments)>
						<!--- Note: the mediaUrl is the full image that was uploaded. We also want to use the thumbnail that was created when the image was uploaded on the client side (when the user clicked on the upload button) instead. The only difference between the paths is that the image is saved into the thumbnail folder.  --->
						<cfset mediaThumbnailUrl = replaceNoCase(mediaUrl, 'enclosures', 'enclosures/thumbnails')>
						<!---<cfoutput>i: #i# mediaId: #mediaId# title: #title# link: #link#<br/></cfoutput>--->
							
						<cftransaction>
							
							<cftransaction>
								<!--- Load the media ORM database object. --->
								<cfset MediaDbObj = entityLoad("Media", { MediaId = thisMediaId }, "true" )>
								<!--- Save the media title into the media table as well. This may not be present --->
								<cfset MediaDbObj.setMediaTitle(title)>
								<!--- Save it. We're not going to set the date. --->
								<cfset EntitySave(MediaDbObj)>
							</cftransaction>
								
							<!--- Create a new carousel and carousel db object. We also want to create a single carousel record. Only do this once as we don't want to create multiple records in this table.  --->
							<cfif i eq 1>
								<cftransaction>
									<cfset CarouselDbObj = entityNew("Carousel")>
									<!--- Insert the new carousel name 'Gallery1, 2, 3, etc' --->
									<cfset CarouselDbObj.setCarouselName(arguments.mediaIdList)>
									<cfset CarouselDbObj.setCarouselEffect(arguments.effect)>
									<cfset CarouselDbObj.setCarouselShader(arguments.shader)>
									<cfset CarouselDbObj.setCarouselTextShadow(listFind("none,soft,strong,glow", arguments.carouselTextShadow) ? arguments.carouselTextShadow : "")>
									<cfset CarouselDbObj.setCarouselTextShadowColor(reFind("^##[0-9A-Fa-f]{3,8}$", arguments.carouselTextShadowColor) ? arguments.carouselTextShadowColor : "")>
									<cfset CarouselDbObj.setDate(application.blog.blogNow())>
									<!---Save the entity--->
									<cfset EntitySave(CarouselDbObj)>
										
									<!--- Get the Id --->
									<cfset carouselId = CarouselDbObj.getCarouselId()>
								</cftransaction>
									
								<!--- Now, assign the new carousel to the post - or the page collection, when this carousel is a Page Collection's hero enclosure instead of a Post's. --->
								<cftransaction>
									<cfif len(arguments.postId)>
										<!--- Load the post entity --->
										<cfset PostDbObj = entityLoad("Post", { PostId = arguments.postId }, "true" )>

										<!--- Set the enclosureCarousel --->
										<cfset PostDbObj.setEnclosureCarousel(CarouselDbObj)>
										<!--- Last hero wins (blog.cfc applyLastHeroWins): a carousel takes the place of every other hero. --->
										<cfset application.blog.posts.applyLastHeroWins(PostDbObj, "carousel")>

										<!--- Save it. We're not going to set the date. --->
										<cfset EntitySave(PostDbObj)>
									<cfelseif len(arguments.pageCollectionId)>
										<cfset PageCollectionDbObj = entityLoad("PageCollection", { PageCollectionId = arguments.pageCollectionId }, "true" )>
										<cfset PageCollectionDbObj.setEnclosureCarousel(CarouselDbObj)>
										<cfset PageCollectionDbObj.setEnclosureMedia(javaCast("null",""))>
										<cfset PageCollectionDbObj.setEnclosureMap(javaCast("null",""))>
										<cfset EntitySave(PageCollectionDbObj)>
									</cfif>
								</cftransaction>
								<!--- The public collection pages are cached - clear them so the new carousel shows. --->
								<cfif len(arguments.pageCollectionId)>
									<cfset application.blog.flushGalaxieCache('pageCollection')>
								</cfif>

							</cfif><!---<cfif i eq 1>--->
							
							<cftransaction>
								<!--- Load the font entity --->
								<cfset FontDbObj = EntityLoadByPk("Font", carouselFontDropdown)>
								
								<!--- Create a new Media Gallery Item entity --->
								<cfset CarouselItemDbObj = entityNew("CarouselItem")>
								<!--- Set the mediaRef using the media db object --->
								<cfset CarouselItemDbObj.setMediaRef(MediaDbObj)>
								<!---And create the relationship to the carousel object--->
								<cfset CarouselItemDbObj.setCarouselRef(CarouselDbObj)>
								<!--- Save the font properties. Note: there is only one choice in the UI, however, I may add other dropdowns for each item in the future. I am keeping the font ref here instead of its logical placement in the parent carousel table.  --->
								<cfset CarouselItemDbObj.setCarouselItemTitleFontRef(FontDbObj)>
								<cfset CarouselItemDbObj.setCarouselItemTitleFontColor(fontColor)>	
								<!--- Save the title, body, and the URL --->
								<cfset CarouselItemDbObj.setCarouselItemTitle(title)>
								<cfset CarouselItemDbObj.setCarouselItemBody(body)>
								<cfset CarouselItemDbObj.setCarouselItemUrl(link)>
								<cfset CarouselItemDbObj.setDate(application.blog.blogNow())>

								<!--- Save the entity --->
								<cfset EntitySave(CarouselItemDbObj)>
							</cftransaction>
								
						</cftransaction>
						
					</cfloop><!---<cfloop from="1" to="#listLen(arguments.mediaIdList, '_')#" index="i">--->
						
					<!--- Return a gallery iframe to the client.--->
					<!--- Get the HTML for this carousel.  --->
					<cfset thumbnailHtml = RendererObj.renderCarouselPreview(carouselId,'postEditor')>
						
				</cfif><!---<cfif not error>--->
			<cfelse><!---<cfif application.Udf.isLoggedIn()>--->	
				<cfset error = true>
				<cfset errorMessage = errorMessage & "<li>Not logged on</li>">	
			</cfif><!---<cfif application.Udf.isLoggedIn()>--->
		</cfif><!---<cfif arguments.action eq 'update'>--->
		
		<!--- Prepare the default response objects --->
		<cfif error>
			<!--- Set the error response --->
			<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			<!--- If there is an error, serialize the response --->
    		<cfset response = serializeJSON( response ) />
		<cfelse>
			<!--- Send back our html --->
			<cfset response = thumbnailHtml>
		</cfif>
    
    	<!--- Send the response back to the client. --->
    	<cfreturn response>

	</cffunction>

	<!---******************************************************************************************************
		Hero image pool functions - the blog-wide shared photo pool for BlogOption.NoImageFallbackMode='pool'
		(see Renderer.cfc's getHeroFallbackHtml()). Reuses the Carousel/CarouselItem entities, same as a Post's
		own enclosure carousel, but owned by BlogOption instead - the admin UI for this is heroImagePool.cfm.
	*******************************************************************************************************--->

	<cffunction name="getHeroImagePool" access="remote" output="false" returnformat="json"
			hint="Returns the current hero image pool's items (empty array if no pool has been created yet), for heroImagePool.cfm's management grid.">
		<cfargument name="csrfToken" default="" required="true">

		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>

		<cfset var poolCarouselId = application.blog.media.getHeroImagePoolCarouselId()>
		<cfset var getPoolItems = []>
		<cfif len(poolCarouselId)>
			<cfset getPoolItems = application.blog.media.getCarousel(poolCarouselId)>
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn getPoolItems>
		<cfelse>
			<cfreturn serializeJSON(getPoolItems)>
		</cfif>

	</cffunction>

	<cffunction name="addHeroImagePoolItem" access="remote" output="false" returnformat="json"
			hint="Adds an already-uploaded Media (via uploadImage, called separately by the client first) to the hero image pool, creating the pool's own Carousel lazily on first use.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="mediaId" type="numeric" required="yes">

		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>

		<cfset var poolCarouselId = application.blog.media.getHeroImagePoolCarouselId()>
		<cfset var poolCarousel = "">
		<cfset var getFont = "">
		<cfset var defaultFont = "">
		<cfset var newItem = "">
		<cfset var thisResponse = {}>
		<cfset var currentPoolItems = "">
		<!--- Hard cap - unbounded before this, since heroImagePool.cfm's Add Photo button has no client-side limit
		of its own and this was just a plain Carousel/CarouselItem pair with no count check on insert. 75 is a
		deliberate, arbitrary ceiling (not derived from any technical constraint) - just a sane stopping point for
		a shared photo pool meant to be a curated rotation, not an unbounded media library. --->
		<cfset var maxHeroImagePoolItems = 75>

		<cfif len(poolCarouselId)>
			<cfset currentPoolItems = application.blog.media.getCarousel(poolCarouselId)>
			<cfif arrayLen(currentPoolItems) gte maxHeroImagePoolItems>
				<cfset thisResponse["success"] = false>
				<cfset thisResponse["errorMessage"] = "The hero image pool is capped at #maxHeroImagePoolItems# images. Remove one before adding another.">
				<cfif application.serverProduct eq 'Lucee'>
					<cfreturn thisResponse>
				<cfelse>
					<cfreturn serializeJSON(thisResponse)>
				</cfif>
			</cfif>
		</cfif>

		<cftransaction>
			<cfif len(poolCarouselId)>
				<cfset poolCarousel = entityLoadByPK("Carousel", poolCarouselId)>
			<cfelse>
				<!--- Lazily create the pool's Carousel - nothing owns it (no PostRef/PageCollectionRef), it's reached only via BlogOption.HeroImagePoolCarouselRef. --->
				<cfset poolCarousel = entityNew("Carousel")>
				<cfset poolCarousel.setCarouselName("Hero Image Pool")>
				<cfset poolCarousel.setCarouselTitle("")>
				<cfset poolCarousel.setCarouselEffect("")>
				<cfset poolCarousel.setCarouselShader("")>
				<cfset poolCarousel.setDate(application.blog.blogNow())>
				<cfset entitySave(poolCarousel)>
				<cfset ormFlush()>
				<cfset application.BlogOptionDbObj.setHeroImagePoolCarouselRef(poolCarousel)>
				<cfset entitySave(application.BlogOptionDbObj)>
			</cfif>

			<!--- blog.cfc's getCarousel() inner-joins on CarouselItemTitleFontRef, so any item missing one is
			silently excluded from every render - title/font are otherwise meaningless here since pool items never
			show a title, so any valid Font row satisfies the join. --->
			<cfquery name="getFont" dbtype="hql">
				SELECT new Map (
					Font.FontId as FontId
				)
				FROM Font as Font
			</cfquery>
			<cfif arrayLen(getFont)>
				<cfset defaultFont = entityLoadByPK("Font", getFont[1]["FontId"])>
			</cfif>

			<cfset newItem = entityNew("CarouselItem")>
			<cfset newItem.setCarouselRef(poolCarousel)>
			<cfset newItem.setMediaRef(entityLoadByPK("Media", arguments.mediaId))>
			<cfif isObject(defaultFont)>
				<cfset newItem.setCarouselItemTitleFontRef(defaultFont)>
			</cfif>
			<cfset newItem.setCarouselItemTitle("")>
			<cfset newItem.setCarouselItemTitleFontColor("")>
			<cfset newItem.setCarouselItemTitleFontSize("")>
			<cfset newItem.setCarouselItemBody("")>
			<cfset newItem.setCarouselItemBodyFontColor("")>
			<cfset newItem.setCarouselItemBodyFontSize("")>
			<cfset newItem.setCarouselItemUrl("")>
			<cfset newItem.setDate(application.blog.blogNow())>
			<cfset entitySave(newItem)>
			<cfset ormFlush()>
		</cftransaction>

		<cfset thisResponse["success"] = true>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn thisResponse>
		<cfelse>
			<cfreturn serializeJSON(thisResponse)>
		</cfif>

	</cffunction>

	<cffunction name="deleteHeroImagePoolItem" access="remote" output="false" returnformat="json"
			hint="Removes one item from the hero image pool.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="carouselItemId" type="numeric" required="yes">

		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>

		<cfset var poolCarouselId = application.blog.media.getHeroImagePoolCarouselId()>
		<cfset var thisItem = "">
		<cfset var thisResponse = {}>

		<!--- Only allow deleting an item that actually belongs to the pool carousel - never trust a raw id from the client without checking ownership. --->
		<cfif len(poolCarouselId)>
			<cfset thisItem = entityLoadByPK("CarouselItem", arguments.carouselItemId)>
			<cfif isObject(thisItem) and isObject(thisItem.getCarouselRef()) and thisItem.getCarouselRef().getCarouselId() eq poolCarouselId>
				<!--- Plain SQL, not entityDelete() - CarouselItem.CarouselRef declares cascade="all" back toward its
				parent Carousel (an unusual direction for cascade, normally set on the parent's one-to-many side),
				and nothing in this codebase has ever deleted a single CarouselItem before now. Verified directly:
				entityDelete() on a CarouselItem throws a Hibernate ConstraintViolationException on commit even in
				total isolation, while a plain DELETE works cleanly. --->
				<cfquery name="deleteItem" datasource="#application.dsn#">
					DELETE FROM CarouselItem WHERE CarouselItemId = <cfqueryparam value="#arguments.carouselItemId#" cfsqltype="cf_sql_integer">
				</cfquery>
				<cfset thisResponse["success"] = true>
			<cfelse>
				<cfset thisResponse["success"] = false>
				<cfset thisResponse["errorMessage"] = "That item does not belong to the hero image pool.">
			</cfif>
		<cfelse>
			<cfset thisResponse["success"] = false>
			<cfset thisResponse["errorMessage"] = "There is no hero image pool yet.">
		</cfif>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn thisResponse>
		<cfelse>
			<cfreturn serializeJSON(thisResponse)>
		</cfif>

	</cffunction>

	<cffunction name="replaceEnclosureWithWebp" access="remote" output="false" returnformat="json"
			hint="Swaps a post's enclosure image for an already-converted WebP file the admin uploads directly (enclosureImageEditor.cfm), without cfimage touching it at all - for a server that can't read or write WebP through cfimage (eg CF2023, unlike the DefaultImageQuality/createSocialMediaImages() pipeline elsewhere, which needs cfimage to actually work with the format). Only Media.MediaUrl/MediaPath change - the existing thumbnail and any social-media crops are left exactly as they were generated from the original upload, since there's no way to regenerate them from a WebP source on a server that can't read one either.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" type="numeric" required="yes">
		<cfargument name="file" default="" required="false">

		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<cfset response = "Invalid token">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn response>
			<cfelse>
				<cfreturn serializeJSON(response)>
			</cfif>
			<cfabort>
		</cfif>

		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>

		<cfset var thisResponse = {}>
		<cfset var PostDbObj = "">
		<cfset var MediaDbObj = "">
		<cfset var UploadObj = "">
		<cfset var destination = "">
		<cfset var newFileName = "">
		<cfset var newFilePath = "">
		<cfset var newFileUrl = "">
		<cfset var oldFilePath = "">

		<cftry>
			<cffile action="uploadAll" accept="image/webp" strict="true" destination="#getTempDirectory()#" mode="644" nameconflict="makeunique" result="UploadObj">
			<cfcatch type="any">
				<cfset thisResponse["success"] = false>
				<cfset thisResponse["errorMessage"] = "Upload failed - make sure the file is a .webp image.">
				<cfif application.serverProduct eq 'Lucee'>
					<cfreturn thisResponse>
				<cfelse>
					<cfreturn serializeJSON(thisResponse)>
				</cfif>
			</cfcatch>
		</cftry>

		<cfif not arrayLen(UploadObj) or listLast(UploadObj[1].serverFile, ".") neq "webp">
			<cfset thisResponse["success"] = false>
			<cfset thisResponse["errorMessage"] = "That file isn't a .webp image.">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn thisResponse>
			<cfelse>
				<cfreturn serializeJSON(thisResponse)>
			</cfif>
		</cfif>

		<cfset PostDbObj = entityLoadByPK("Post", arguments.postId)>
		<cfif not isObject(PostDbObj) or not isObject(PostDbObj.getEnclosureMedia())>
			<cffile action="delete" file="#UploadObj[1].serverDirectory#/#UploadObj[1].serverFile#">
			<cfset thisResponse["success"] = false>
			<cfset thisResponse["errorMessage"] = "This post has no enclosure image to swap yet - upload one normally first.">
			<cfif application.serverProduct eq 'Lucee'>
				<cfreturn thisResponse>
			<cfelse>
				<cfreturn serializeJSON(thisResponse)>
			</cfif>
		</cfif>
		<cfset MediaDbObj = PostDbObj.getEnclosureMedia()>

		<cftransaction>
			<!--- Same destination folder as a normal enclosure upload, keeping the current file's own base name -
			only the extension changes to .webp - so this doesn't leave a second, differently-named copy floating
			around alongside the original once the old one is cleaned up below. --->
			<cfset destination = ImageObj.getImageUploadDestination('enclosure')>
			<cfset oldFilePath = MediaDbObj.getMediaPath()>
			<cfset newFileName = listFirst(getFileFromPath(oldFilePath), ".") & ".webp">
			<cfset newFilePath = destination & "\" & newFileName>
			<cfset newFileUrl = application.baseUrl & "/enclosures/" & newFileName>

			<cffile action="copy" source="#UploadObj[1].serverDirectory#/#UploadObj[1].serverFile#" destination="#newFilePath#">
			<cffile action="delete" file="#UploadObj[1].serverDirectory#/#UploadObj[1].serverFile#">

			<cfset MediaDbObj.setMediaPath(newFilePath)>
			<cfset MediaDbObj.setMediaUrl(newFileUrl)>
			<cfset EntitySave(MediaDbObj)>

			<!--- Clean up the old file, but only once the new one is confirmed in place and the DB is updated - and
			only if it's genuinely a different file (a re-swap over an existing .webp would otherwise delete the file
			this just wrote). --->
			<cfif oldFilePath neq newFilePath and fileExists(oldFilePath)>
				<cffile action="delete" file="#oldFilePath#">
			</cfif>
		</cftransaction>

		<cfset thisResponse["success"] = true>
		<cfset thisResponse["mediaUrl"] = newFileUrl>

		<cfif application.serverProduct eq 'Lucee'>
			<cfreturn thisResponse>
		<cfelse>
			<cfreturn serializeJSON(thisResponse)>
		</cfif>

	</cffunction>

	<!---******************************************************************************************************
		Media functions
	*******************************************************************************************************--->

	<cffunction name="uploadImage" access="remote" output="false" returnformat="json"
			hint="This function uploads an image and inserts a media record into the database. If the updates were successful, it returns an empty json array.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="mediaProcessType" type="string" default="enclosure" required="false" hint="What media files are we processing? This string determines how to process the image. For example, with enclosures, we want to create social media sharing images for Facebook and Twitter, we are also processing images for galleries and carousels.">
		<cfargument name="mediaTitle" type="string" default="" required="false">
		<!--- The media type determines what to do with the image. Supported types are found in the media type db table. --->
		<cfargument name="mediaType" type="string" default="image" required="false">
		<cfargument name="postId" default="" required="false">
		<!--- Some images may not have a comment (ie a post) --->
		<cfargument name="commentId" default="" required="false">
		<!--- Blog images (ie Logos, backgrounds, etc) have a themeId --->
		<cfargument name="themeId" default="" required="false">
		<!--- User profile images have a userId --->
		<cfargument name="userId" default="" required="false">
		<!--- Page Collection hero images have a pageCollectionId --->
		<cfargument name="pageCollectionId" default="" required="false">
		<!--- Arguments that are not sent but need to be there after the May 13th 2025 CF update --->
		<cfargument name="selectorId" default="" required="false">	
		<!--- The image is sent as a file argument. --->
		<cfargument name="file" default="" required="false">
		<!--- files may be send in when uploading an image gallery --->
		<cfargument name="files" default="" required="false">
		<!--- The per-upload compression slider (enclosureImageEditor.cfm), pre-filled from Blog Options' own
		DefaultImageQuality but adjustable per image. Blank when not sent (eg. every OTHER caller of this function -
		logos, backgrounds, profile pictures, theme images, etc - none of which pass this argument), in which case
		the site default is used. Only meaningful for jpg/webp - see the mime-type check below. --->
		<cfargument name="quality" default="" required="false">

		<!--- Make sure that output is turned on when debugging --->
		<cfset debug = false>
		<!--- Resolve the quality to actually use once, here, rather than re-deriving it at each write site below. --->
		<cfset resolvedImageQuality = len(trim(arguments.quality)) ? val(arguments.quality) : application.BlogOptionDbObj.getDefaultImageQuality()>
		<!--- Save a list of actions taken --->
		<cfparam name="mediaActions" default="">
		<!--- The mediaId is not returned when saving a profile image or an image used in themes (logos, etc) --->
		<cfparam name="mediaId" default="">
		<!--- Image optimizations for social sharing. These should be set to true if the image is an enclosure and it is large enough to optimize. --->
		<cfparam name="facebookOptimized" default="false" type="boolean">
		<cfparam name="twitterOptimized" default="false" type="boolean">
		<cfparam name="googleOptimized" default="false" type="boolean">
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Galleries and carousels are using Uppy's bundle option and sending the files all at once. The logic is different when using this pathway --->
		<cfparam name="usingUppyBundleOption" default="false">
		<cfif mediaProcessType eq 'gallery' or mediaProcessType eq 'carousel'> 
			<cfset usingUppyBundleOption = true>
		</cfif>
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>

			<!--- Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/. --->

			<!--- There are three main processes here- inspecting and uploading the image(s), saving the data to the database, and returning data back to the client..
			A Upload the original image to a temp directory and check for sanity, create thumbnail and social media images for enclosures, and moving the image to the proper folder.
			B Save the image data to the database.
			C Return the data to the client. --->
			
			<!--- ************************************ A1 Inspect images and upload them ************************************ --->
			<!--- Allowed mime types. --->
			<cfset acceptedMimeTypes = {
				'image/jpeg': {extension: 'jpg'},
				'image/gif': {extension: 'gif'},
				'image/webp': {extension: 'webp'},
				'image/png': {extension: 'png'}
			}>

			<!--- Reject anything over 25MB. Generous headroom for a high-resolution source photo (well past the
			1920x1440 master resolution these get cropped down to), while still ruling out someone uploading a huge
			uncompressed TIFF/BMP-style file by mistake. Checked per-file below (see the loop), after upload - cffile
			has no attribute to reject a file by size before it uploads. The CF Administrator's own Server Settings
			> Request Tuning > "Maximum size of post data" is the real first line of defense against a truly
			enormous request, and should be set there too as a blanket ceiling across every upload endpoint, not
			just this one. --->
			<cfset imageMaxFileSizeBytes = 25 * 1024 * 1024>

			<!--- ******************************* A2- Upload the image(s) to a temp directory ******************************* --->
			<!--- Put this in a catch block --->
			<cftry>

				<!--- Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, and we need some extra logic to differentiate them. --->

				<!--- When we are uploading for the gallery or carousel, we need to make sure to upload the files sequentially and are using Uppy's bundle option which sends all of the images at once. Since we are not looping through each image individually, we need to use a query object to store the file results --->
				<cfif usingUppyBundleOption>
					
					<!--- Create a query to hold the response sent back to the client. --->
					<cfset responseQuery = queryNew("error,errorMessage,mediaId,location,clientFile", "bit,varchar,integer,varchar,varchar")>
						
				</cfif><!---<cfif mediaProcessType eq 'gallery' or mediaProcessType eq 'carousel'>--->
						
				<!--- We are using using uploadAll for all uploads. We are using mode 644 for Linux clients to set permissions --->
				<cffile 
					action="uploadAll" 
					accept="#structKeyList(acceptedMimeTypes)#"
					strict="true" 
					destination="#getTempDirectory()#" 
					mode = "644"
					nameconflict="overwrite"
					result="UploadObj">
				
				<cfif debug>
					<!--- Note: the json will be malformed when using this, but it will show you the results of the upload --->
					<cfdump var="#UploadObj#">
				</cfif>
					
				<!--- **************************************** A3 Check for sanity  **************************************** --->
				<cfcatch type="any">
					<!--- File is not written to disk if error is thrown  --->
					<!--- Prevent zero length files --->
					<cfif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Zero length file</li>">
					<!--- Prevent invalid file types --->
					<cfelseif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>">
					<!--- Prevent empty form field --->
					<cfelseif findNoCase( "did not contain a file.", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Empty form</li>">
					<!--- Catch all other errors --->
					<cfelse>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>">
					</cfif>
							
					<!--- If there is an error when using the bundled option, dump it into the result query --->
					<cfif usingUppyBundleOption>
						<cfset queryAddRow(responseQuery)>
						<!--- Set the values --->
						<cfset querySetCell(responseQuery,"error",true)>
						<cfset querySetCell(responseQuery,"errorMessage","#errorMessage#")>
						<cfset querySetCell(responseQuery,"mediaId","")>
						<cfset querySetCell(responseQuery,"location","")>
					</cfif><!---<cfif usingUppyBundleOption>--->
				</cfcatch>
			</cftry>

			<!---  A4 If there are no errors, create thumbnails for enclosures, get image data, move the image to the desired destination and return the image path info --->
			<cfif not error>
					
				<!--- There can be one or more images. Loop through the image array provided by cffile --->
				<cfloop array="#UploadObj#" item="image">

					<!--- Reject an oversized image now, before it ever reaches thumbnail/social-crop generation or
					its permanent destination - delete the temp copy and report the error the same way an actual
					upload failure above does (a row in responseQuery for a gallery/carousel bundle, so the rest of
					the batch still processes; otherwise an early error return for a single-file upload). --->
					<cfif image.fileSize gt imageMaxFileSizeBytes>
						<cffile action="delete" file="#image.ServerDirectory#/#image.ServerFile#">
						<cfset oversizedMessage = "<li>Image is too large (" & numberFormat(image.fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is " & (imageMaxFileSizeBytes / 1024 / 1024) & "MB.</li>">
						<cfif usingUppyBundleOption>
							<cfset queryAddRow(responseQuery)>
							<cfset querySetCell(responseQuery,"error",true)>
							<cfset querySetCell(responseQuery,"errorMessage","#oversizedMessage#")>
							<cfset querySetCell(responseQuery,"mediaId","")>
							<cfset querySetCell(responseQuery,"location","")>
							<cfcontinue>
						<cfelse>
							<cfset response = {}>
							<cfset response["errorMessage"] = "<ul>#oversizedMessage#</ul>">
							<cfif application.serverProduct eq 'Lucee'>
								<cfreturn response>
							<cfelse>
								<cfreturn serializeJSON(response)>
							</cfif>
						</cfif>
					</cfif>

					<!--- Set our final destination. To reduce potential confilict between the image names, we are saving each type of media in its own folder --->
					<cfset destination = ImageObj.getImageUploadDestination(arguments.mediaProcessType)>
					
					<!--- Determine if the image already exists. This flag will be used to determine whether to update or insert the record into the database. --->
					<cfif fileExists(destination & image.ServerFile)>
						<cfset imageExists = true>
					<cfelse>
						<cfset imageExists = false>
					</cfif>
					
					<!--- Create our thumbnail image (for presentation in the administrative interface). The thumbnails are created for enclosures (posts), carousels, and fancybox when creating a gallery (createThumbnail(source, fileName). We do not want to create thumbnails of smaller images, such as our Logos, user profile images, etc --->
					<cfif mediaProcessType eq 'enclosure' or mediaProcessType eq 'carousel' or mediaProcessType eq 'gallery' or mediaProcessType eq 'pageCollectionHero'>
						<cfset createThumbnail = true>
					<cfelse>
						<cfset createThumbnail = false>
					</cfif>
					<!--- Create the thumbnail --->
					<cfif createThumbnail>
						<cfset thumbnail = ImageObj.createThumbnail('#image.ServerDirectory & '/' & image.ServerFile#', '#image.ServerFile#')>
						<cfif isDefined("thumbnail")>
							<cfset mediaActions = listAppend(mediaActions, 'Thumbnail Image')>
						</cfif>
						<cfif debug><cfdump var="#thumbnail#"></cfif>
					</cfif>
					<!--- The card-sized copy for the home page and the other card lists (2026-10-31, owner: the cards showed the full-size
					upload). A post's picture, a hero cover image or a page collection's picture. --->
					<cfif mediaProcessType eq 'enclosure' or mediaProcessType eq 'heroCoverImage' or mediaProcessType eq 'pageCollectionHero'>
						<cfif len(ImageObj.createCardImage(image.ServerDirectory & '/' & image.ServerFile))>
							<cfset mediaActions = listAppend(mediaActions, 'Card Image')>
						</cfif>
					</cfif>
					
					<!--- Get image data. --->
					<!--- Get the image height and width. Note: as a matter of principle, this should always be done after uploading the image as there may be errors and we want to extract them in the cffile logic. This also allows us to read the saved object rather than the file field name which may be different depending upon the interface. --->
					<cfimage 
						action = "info"
						source = "#image.ServerDirectory & '/' & image.ServerFile#"
						structname="imageInfo">

					<!--- Determine the mime type --->
					<cfset mimeType = fileGetMimeType( image.ServerDirectory & '/' & image.ServerFile, true )>
					
					<!--- Move the file to the final destination. --->
					<cffile
						action="move"
						source="#image.serverDirectory#/#image.serverFile#"
						destination="#destination#"
						mode="644">

					<!--- Gallery and carousel pictures are shown at their full size (a gallery's enlarged view, every
					carousel slide), and until now they were only recompressed, never resized - a 6000px camera photo
					went to every visitor at 6000px. Scale them down so the longest side is at most 1920px, which still
					fills a large screen. Smaller pictures are left alone, and animated GIFs are skipped (a resize keeps
					only the first frame). The resized copy is written with the same quality the recompress below would
					use, so the picture is only re-encoded once. --->
					<cfset imageRewritten = false>
					<cfset maxGalleryImageSide = 1920>
					<cfif (mediaProcessType eq 'gallery' or mediaProcessType eq 'carousel')
							and (imageInfo.width gt maxGalleryImageSide or imageInfo.height gt maxGalleryImageSide)
							and not findNoCase("gif", mimeType)>
						<cftry>
							<cfset resizedImage = imageRead(destination & image.serverFile)>
							<cfset imageScaleToFit(resizedImage, maxGalleryImageSide, maxGalleryImageSide, "highQuality")>
							<!--- Quality only matters for lossy formats; 1 (100%) for png. --->
							<cfif findNoCase("jpg", mimeType) or findNoCase("jpeg", mimeType) or findNoCase("webp", mimeType)>
								<cfset imageWrite(resizedImage, destination & image.serverFile, resolvedImageQuality, true)>
							<cfelse>
								<cfset imageWrite(resizedImage, destination & image.serverFile, 1, true)>
							</cfif>
							<!--- The width and height are saved with the picture below, so record the new size. --->
							<cfset imageInfo.width = imageGetWidth(resizedImage)>
							<cfset imageInfo.height = imageGetHeight(resizedImage)>
							<cfset imageRewritten = true>
							<cfset mediaActions = listAppend(mediaActions, 'Resized Image')>
							<cfcatch type="any">
								<!--- Keep the original if resizing fails for any reason (eg. an engine without webp
								read/write support) - never block the upload over this. --->
							</cfcatch>
						</cftry>
					</cfif>

					<!--- Recompress in place, using the resolved quality (per-upload slider, or Blog Options' own
					default) - only for lossy formats (jpg/webp), where cfimage's own "quality" attribute actually
					does something; a no-op for png/gif source uploads (checked client-side too - see
					enclosureImageEditor.cfm - but re-checked here since this function is called by more than one
					UI path, and never for images already at 1.0/100%, which is the same thing as not recompressing
					at all. --->
					<cfif not imageRewritten and resolvedImageQuality lt 1 and (findNoCase("jpg", mimeType) or findNoCase("jpeg", mimeType) or findNoCase("webp", mimeType))>
						<cftry>
							<cfimage action="write" source="#destination##image.serverFile#" destination="#destination##image.serverFile#" quality="#resolvedImageQuality#" overwrite="yes">
							<cfcatch type="any">
								<!--- Leave the originally-moved file as-is if recompression fails for any reason (eg.
								an older CF/Lucee version without webp write support) - never block the upload over
								this. --->
							</cfcatch>
						</cftry>
					</cfif>

					<!--- Get the full path and the name of the file. --->
					<cfif mediaProcessType eq 'post'>
						<cfset imageUrl = application.baseUrl & "/enclosures/post/" & image.serverFile>
					<cfelseif mediaProcessType eq 'gallery'>
						<cfset imageUrl = application.baseUrl & "/enclosures/gallery/" & image.serverFile>
					<cfelseif mediaProcessType eq 'carousel'>
						<cfset imageUrl = application.baseUrl & "/enclosures/carousel/" & image.serverFile>
					<cfelseif mediaProcessType eq 'headerBackgroundImage' or mediaProcessType eq 'menuBackgroundImage'>
						<cfset imageUrl = application.baseUrl & "/images/header/" & image.serverFile>
					<cfelseif mediaProcessType eq 'headerBodyDividerImage'>
						<cfset imageUrl = application.baseUrl & "/images/divider/" & image.serverFile>
					<cfelseif mediaProcessType contains 'Background'>
						<cfset imageUrl = application.baseUrl & "/images/background/" & image.serverFile>
					<cfelseif mediaProcessType contains 'Logo' or mediaProcessType eq 'footerImage'>
						<cfset imageUrl = application.baseUrl & "/images/logo/" & image.serverFile>
					<cfelseif arguments.mediaProcessType eq 'mediaVideoCoverUrl'>
						<cfset imageUrl = application.baseUrl & "/enclosures/videos/" & image.serverFile>
					<cfelseif arguments.mediaProcessType eq 'heroCoverImage'>
						<cfset imageUrl = application.baseUrl & "/enclosures/" & image.serverFile>
					<cfelseif arguments.mediaProcessType eq 'profilePicture' or arguments.mediaProcessType eq 'userBio'>
						<cfset imageUrl = application.baseUrl & "/images/photo/" & image.serverFile>
					<!--- Custom content types --->
					<cfelseif arguments.mediaProcessType contains 'header'>
						<cfset imageUrl = application.baseUrl & "/images/header/" & image.serverFile>
					<cfelseif arguments.mediaProcessType contains 'window'>
						<cfset imageUrl = application.baseUrl & "/images/windows/" & image.serverFile>
					<cfelseif arguments.mediaProcessType contains 'pod'>
						<cfset imageUrl = application.baseUrl & "/images/pods/" & image.serverFile>
					<cfelseif arguments.mediaProcessType contains 'footer'>
						<cfset imageUrl = application.baseUrl & "/images/footer/" & image.serverFile>
					<cfelse>
						<!--- Standard pathway --->
						<cfset imageUrl = application.baseUrl & "/enclosures/" & image.serverFile>
					</cfif>
						
					<!--- Set the thumbnail path --->
					<cfif createThumbnail>
						<cfif mediaProcessType contains 'Background'>
							<cfset imageThumbnailUrl = application.baseUrl & "/images/background/thumbnails/" & image.serverFile>
						<cfelse>
							<cfset imageThumbnailUrl = application.baseUrl & "/enclosures/thumbnails/" & image.serverFile>
						</cfif>
					<cfelse>
						<!--- There is no thumbnail --->
						<cfset imageThumbnailUrl = ''>
					</cfif>
						
					<!--- A5 Create social media images for enclosures --->
					<!--- When saving enclosures, create our social media sharing images --->
					<!--- 2026-10-01: also fires for heroCoverImage - this is the actual mechanism that makes a Hero
					Cover Image drive og:image/twitter:image (seoMetaTags.cfm), replacing the old per-post practice
					of hand-typing facebookImageUrlMetaData/twitterImageUrlMetaData XML Post Directives for a
					Gradient/animation post that has no real photo of its own. --->
					<!--- A video's cover (its poster) gets the same share crops (11-05, owner): it is the post's share picture when the post
					has no Hero Cover Image (seoMetaTags.cfm). The crops go in enclosures/{platform}/videos; skipped if the server's path
					would make the crop's path the poster's own (the poster would be overwritten). --->
					<cfset posterCropsSafe = arguments.mediaProcessType eq 'mediaVideoCoverUrl'
						and ImageObj.getSocialMediaDestination(destination & "\" & image.serverFile, 'facebook') neq destination & "\" & image.serverFile>
					<cfif (arguments.mediaProcessType eq 'enclosure' and arguments.mediaType eq 'image') or arguments.mediaProcessType eq 'heroCoverImage' or posterCropsSafe>
						<cftry>
							<!--- Manipulate the image and save it in the social media sharing folders --->
							<cfset socialMediaImagePath = destination & "\" & image.serverFile>
							<!--- Method: createSocialMediaImages(socialMediaImagePath, socialMediaImageType) --->
							<!--- Create a social media sharing image for Facebook --->
							<cfset facebookSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'facebook', '', resolvedImageQuality)>
							<cfif isDefined("facebookSharingImage")>
								<cfset mediaActions = listAppend(mediaActions, 'Facebook Sharing Image')>
								<cfset facebookOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#facebookSharingImage#" label="facebook"></cfif>

							<!--- Twiter... --->
							<cfset twitterSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'twitter', '', resolvedImageQuality)>
							<cfif isDefined("twitterSharingImage")>
								<cfset mediaActions = listAppend(mediaActions, 'Twitter Sharing Image')>
								<cfset twitterOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#twitterSharingImage#"></cfif>
								
							<!--- and the various formats for Google (these are also used for google search) --->
							<cfset google16_9SharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'google', 'google16_9Image', resolvedImageQuality)>
							<cfif isDefined("google16_9SharingImage")>
								<cfset mediaActions = listAppend(mediaActions, 'Google 16x9 Sharing Image')>
								<cfset googleOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#google16_9SharingImage#"></cfif>
								
							<cfset google4_3SharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'google', 'google4_3Image', resolvedImageQuality)>
							<!--- 2026-10-01: fixed - was checking isDefined("google4_3Image"), a variable that's
							never actually set (createSocialMediaImages()'s 3rd argument is just an image-type label
							passed in, not an output variable name) - the real result lands in google4_3SharingImage
							above, so this always fell through silently and "Google 4x3 Sharing Image" never
							appeared in mediaActions even when the crop was generated successfully. --->
							<cfif isDefined("google4_3SharingImage")>
								<cfset mediaActions = listAppend(mediaActions, 'Google 4x3 Sharing Image')>
								<cfset googleOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#google4_3SharingImage#"></cfif>
								
							<cfset google1_1SharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'google', 'google1_1Image', resolvedImageQuality)>
							<!--- 2026-10-01: same fix as google4_3 above - was checking the wrong variable name. --->
							<cfif isDefined("google1_1SharingImage")>
								<cfset mediaActions = listAppend(mediaActions, 'Google 1x1 Sharing Image')>
								<cfset googleOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#google1_1SharingImage#"></cfif>

							<!--- Pinterest - only generated when the source clears the 1000x1500 (2:3) threshold; createSocialMediaImages()
							returns false and writes nothing otherwise, since a smaller/looser crop from a landscape source doesn't fix
							the real problem (wrong shape), it just makes the same bad crop at lower resolution. --->
							<cfset pinterestSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'pinterest', '', resolvedImageQuality)>
							<cfif isDefined("pinterestSharingImage") and pinterestSharingImage>
								<cfset mediaActions = listAppend(mediaActions, 'Pinterest Sharing Image')>
								<cfset pinterestOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#pinterestSharingImage#"></cfif>

							<!--- Classic GalaxieBlog 1200x900 crop - the universal fallback seoMetaTags.cfm now uses
							whenever a platform-specific crop doesn't exist for a post, instead of silently serving
							the full uncropped original. Always generated, no qualifying gate. --->
							<cfset classicSharingImage = ImageObj.createSocialMediaImages(socialMediaImagePath, 'classic', '', resolvedImageQuality)>
							<cfif isDefined("classicSharingImage") and classicSharingImage>
								<cfset mediaActions = listAppend(mediaActions, 'Classic GalaxieBlog 1200x900 Crop')>
								<cfset classicOptimized = true>
							</cfif>
							<cfif debug><cfdump var="#classicSharingImage#"></cfif>

							<cfcatch type="any">
								<cfset errorMessage = "Error creating social media images">
							</cfcatch>
						</cftry>
					</cfif><!---<cfif arguments.mediaProcessType eq 'enclosure'>--->
							
					<!--- B Save images to the database --->
					<!--- There are three separate logical branches here: 1) update the theme setting, 2) update the video cover with an image in the database, and 3) to insert or update a media record. --->
					
					<!--- B1) Update the theme setting table. 5.0 (2026-10-19): the logos too (logoImage, logoImageMobile and
					defaultLogoImageForSocialMediaShare) - a logo uploaded in Theme Settings was saved as a file but never set on the
					theme, so it was gone when Theme Settings reloaded. Theme pictures are stored from /images/ on, without the blog's
					base URL (as Theme Settings' own save does); with it, a blog in a folder showed /blog/blog/images/... --->
					<cfif arguments.mediaProcessType contains 'Background' or arguments.mediaProcessType eq 'footerImage'
							or listFindNoCase("logoImage,logoImageMobile,defaultLogoImageForSocialMediaShare", arguments.mediaProcessType)>
						<cfinvoke component="#application.blog.themes#" method="saveTheme" returnvariable="themeId">
							<cfinvokeargument name="themeId" value="#arguments.themeId#" />
							<cfinvokeargument name="#arguments.mediaProcessType#" value="#StringUtilsObj.setThemeFilePath(imageUrl)#" />
						</cfinvoke>
					<!--- B2) We only want to update the MediaVideoCoverUrl column when updating the video cover. We don't  need to insert a new media record here. --->
					<cfelseif arguments.mediaProcessType eq 'mediaVideoCoverUrl'>
						
						<!--- Get the mediaId for this enclosure. --->
						<cfset mediaId = application.blog.media.getEnclosureMediaIdByPostId(arguments.postId)>
							
						<cfinvoke component="#application.blog.media#" method="updateMediaRecord" returnvariable="mediaId">
							<cfinvokeargument name="mediaId" value="#mediaId#" />
							<cfinvokeargument name="mediaVideoCoverUrl" value="#imageUrl#" />
						</cfinvoke>
							
					<cfelseif arguments.mediaProcessType eq 'profilePicture'>

						<cfinvoke component="#application.blog.users#" method="saveUserProfileImage">
							<cfinvokeargument name="userId" value="#arguments.userId#" />
							<cfinvokeargument name="profilePicture" value="#imageUrl#" />
						</cfinvoke>

					<!--- B1b) Page Collection hero image - a plain field on the PageCollection entity, same shape as the theme-background case above. --->
					<cfelseif arguments.mediaProcessType eq 'pageCollectionHero'>

						<cfinvoke component="#application.blog.pageCollections#" method="savePageCollectionHeroImage">
							<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
							<cfinvokeargument name="heroImageUrl" value="#imageUrl#" />
						</cfinvoke>

					<!--- B1c) Hero Cover Image - a plain field on the Post entity, same shape as pageCollectionHero
					above - 2026-10-01. Not a Media-table record (unlike mediaVideoCoverUrl/B3 below): this is for
					a post with no real media enclosure at all (Gradient/animation/generated fallback), so there's no
					existing Media row to attach a cover to. --->
					<cfelseif arguments.mediaProcessType eq 'heroCoverImage'>

						<cfinvoke component="#application.blog.posts#" method="savePostHeroCoverImage">
							<cfinvokeargument name="postId" value="#arguments.postId#" />
							<cfinvokeargument name="heroCoverImageUrl" value="#imageUrl#" />
						</cfinvoke>

					<cfelse>
						
						<!--- B3) Update or insert a new media record. 
						Note: this must be put in a cflock otherwise the mediaid may be duplicated. --->
						<cflock type="exclusive" timeout="15">
							<cfif imageExists>
								<!--- Update the record in the database --->
								<cfinvoke component="#application.blog.media#" method="updateMediaRecord" returnvariable="mediaId">
									<cfif len(arguments.postId)>
										<cfinvokeargument name="postId" value="#arguments.postId#" />
									</cfif>
									<cfif len(arguments.commentId)>
										<cfinvokeargument name="commentId" value="#arguments.commentId#" />
									</cfif>
									<cfif len(arguments.pageCollectionId)>
										<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
									</cfif>
									<cfinvokeargument name="mediaPath" value="#destination & "\" & image.serverFile#" />

									<cfinvokeargument name="mediaUrl" value="#imageUrl#" />
									<cfinvokeargument name="MediaThumbnailUrl" value="#imageThumbnailUrl#" />
									<cfinvokeargument name="mediaTitle" value="#arguments.mediaTitle#" />
									<cfinvokeargument name="mediaType" value="#arguments.mediaType#" />
									<cfinvokeargument name="mimeType" value="#mimeType#" />
									<cfif arguments.mediaProcessType eq 'enclosure'>
										<cfinvokeargument name="enclosure" value="true" />
									<cfelse>
										<cfinvokeargument name="enclosure" value="false" />
									</cfif>
									<cfinvokeargument name="mediaHeight" value="#imageInfo.height#" />
									<cfinvokeargument name="mediaWidth" value="#imageInfo.width#" />
									<cfinvokeargument name="mediaSize" value="#image.filesize#" />
									<cfinvokeargument name="facebookOptimized" value="#facebookOptimized#" />
									<cfinvokeargument name="twitterOptimized" value="#twitterOptimized#" />
									<cfinvokeargument name="googleOptimized" value="#googleOptimized#" />
								</cfinvoke>
							<cfelse><!---<cfif imageExists>--->
								<!--- Insert the record to the database. --->
								<cfinvoke component="#application.blog.media#" method="insertMediaRecord" returnvariable="mediaId">
									<cfif len(arguments.postId)>
										<cfinvokeargument name="postId" value="#arguments.postId#" />
									</cfif>
									<cfif len(arguments.commentId)>
										<cfinvokeargument name="commentId" value="#arguments.commentId#" />
									</cfif>
									<cfif len(arguments.pageCollectionId)>
										<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
									</cfif>
									<cfinvokeargument name="mediaPath" value="#destination & "\" & image.serverFile#" />
									<cfinvokeargument name="mediaUrl" value="#imageUrl#" />
									<cfinvokeargument name="MediaThumbnailUrl" value="#imageThumbnailUrl#" />
									<cfinvokeargument name="mediaTitle" value="#arguments.mediaTitle#" />
									<cfinvokeargument name="mediaType" value="#arguments.mediaType#" />
									<cfinvokeargument name="mimeType" value="#mimeType#" />
									<cfif arguments.mediaProcessType eq 'enclosure'>
										<cfinvokeargument name="enclosure" value="true" />
									<cfelse>
										<cfinvokeargument name="enclosure" value="false" />
									</cfif>
									<cfinvokeargument name="mediaHeight" value="#imageInfo.height#" />
									<cfinvokeargument name="mediaWidth" value="#imageInfo.width#" />
									<cfinvokeargument name="mediaSize" value="#image.filesize#" />
									<cfinvokeargument name="facebookOptimized" value="#facebookOptimized#" />
									<cfinvokeargument name="twitterOptimized" value="#twitterOptimized#" />
									<cfinvokeargument name="googleOptimized" value="#googleOptimized#" />
								</cfinvoke>
							</cfif><!---<cfif imageExists>--->
						</cflock>

						<!--- Keep the plain HeroImageUrl field (what every front-end template and the Page Collection
						Detail preview actually read) in sync with this Enclosure-based upload - otherwise a new hero
						image uploaded here never shows up anywhere, since HeroImageUrl is a separate field that
						nothing else in this branch touches. --->
						<cfif len(arguments.pageCollectionId)>
							<cfinvoke component="#application.blog.pageCollections#" method="savePageCollectionHeroImage">
								<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
								<cfinvokeargument name="heroImageUrl" value="#imageUrl#" />
							</cfinvoke>
						</cfif>
					</cfif><!---<cfif arguments.mediaProcessType eq 'mediaVideoCoverUrl'>--->
								
					<!--- When using the bundled option, dump the response into the result query. We must do this for every file within the file loop --->
					<cfif usingUppyBundleOption>
						<cfset queryAddRow(responseQuery)>
						<!--- Set the values --->
						<cfset querySetCell(responseQuery,"error",false)>
						<cfset querySetCell(responseQuery,"errorMessage","")>
						<cfset querySetCell(responseQuery,"location","#imageUrl#")>
						<cfset querySetCell(responseQuery,"mediaId","#mediaId#")>
						<!--- The original file name, so the upload window can put the pictures back in the order it showed them (the server processes them in whatever order the multipart parser hands them over). --->
						<cfset querySetCell(responseQuery,"clientFile","#image.clientFile#")>
					</cfif><!---<cfif usingUppyBundleOption>--->

				</cfloop><!---<cfloop array="#UploadObj#" item="image">--->
							
				<!--- C Return data to the client. --->
				<cfif not usingUppyBundleOption>
					<!--- Create a new location struct with the new image URL, the new mediaId, and all of the actions that were taken. This is needed as we have not yet saved the comment when the image is uploaded, and we want to diaply our actions to the user on success. --->
					<!--- Note: this no longer works in CF2021 (it works in prior versions to CF11). It returns the keys in upper case: 
					<cfset imageUrlString = { location="#imageUrl#", mediaId="#mediaId#", mediaActions="#mediaActions#" }>
					--->
					<cfset imageUrlString["location"] = "#imageUrl#">
					<cfset imageUrlString["mediaId"] = "#mediaId#">
					<cfset imageUrlString["mediaActions"] = "#mediaActions#">

					<!--- Return the structure with the image back to the client --->
					<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
					<cfif application.serverProduct eq 'Lucee'>
						<cfset thisResponse = imageUrlString />
					<cfelse>
						<cfset thisResponse = serializeJSON( imageUrlString ) />
					</cfif>

					<cfreturn thisResponse>

				</cfif><!---<cfif usingUppyBundleOption>--->

			<cfelse>
				<!--- Serialize our error list --->
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			</cfif>
				
			<cfif usingUppyBundleOption> 
				<!--- Return the data as a json object. --->  
				<cfinvoke component="#application.cfJsonComponentPath#" method="convertCfQuery2JsonStruct" returnvariable="jsonResponse">
					<cfinvokeargument name="queryObj" value="#responseQuery#">
					<cfinvokeargument name="includeDataHandle" value="false">
					<cfinvokeargument name="dataHandleName" value="">
				</cfinvoke> 
				<!--- Return it --->
				<cfreturn jsonResponse>
			</cfif><!---<cfif usingUppyBundleOption>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfset thisResponse = response />
			<cfelse>
				<cfset thisResponse = serializeJSON( response ) />
			</cfif>
			
			<cfreturn thisResponse>
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

	</cffunction>

	<cffunction name="uploadVideo" access="remote" output="false" returnformat="json"
			hint="Very similiar to the uploadImage function, but this function uploads a video and inserts a media record into the database. If the updates were successful, it returns an empty json array.">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="mediaProcessType" type="string" default="enclosure" required="false" hint="What media files are we processing? This string determines how to process the image. For example, with enclosures, we want to create social media sharing images for Facebook and Twitter, however, when we process a gallery or an embedded image in a comment, we are not going to need that.">
		<cfargument name="mediaTitle" type="string" default="" required="false">
		<!--- The media type determines what to do with the image. Supported types are found in the media type db table. --->
		<cfargument name="mediaType" type="string" default="largeVideo" required="false">
		<cfargument name="postId" default="" required="false">
		<!--- Some images may not have a comment (ie a post)--->
		<cfargument name="commentId" default="" required="false">
		<cfargument name="pageCollectionId" default="" required="false" hint="Pass in when this video is a Page Collection's hero enclosure instead of a Post's">
		<!--- Uppy posts the file under this field name (see uppyVideoUpload.cfm). It is read by cffile uploadAll, not by this argument, but it must be declared or ColdFusion rejects the call. --->
		<cfargument name="files" default="" required="false">
		<!--- Uppy can also post these file details as form fields. They are not used here, but they must be declared or ColdFusion rejects the call. --->
		<cfargument name="relativePath" default="" required="false">
		<cfargument name="name" default="" required="false">
		<cfargument name="type" default="" required="false">
		<!--- Arguments that are not sent but need to be there after the May 13th 2025 CF update --->
		<cfargument name="selectorId" default="" required="false">	  
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Set the default response object. --->
		<cfset response = {} />
		<!--- Prepare the response object. --->
		<cfset response[ "message" ] = "" />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>

			<!--- This is NOT visitor/user tracking - debugTrace() is a temporary, opt-in diagnostic aid, silent
			(near-zero cost no-op) unless an admin explicitly turns it on for their OWN session via
			TestUtility.cfc's setDebugTrace(), used only while actively reproducing a specific bug, then turned
			back off. It never runs for an ordinary visitor and captures nothing about them. See Udf.cfc's
			debugTrace() for the full explanation. --->
			<cfset debugTraceLocal("uploadVideo:start", {mediaProcessType: arguments.mediaProcessType, mediaType: arguments.mediaType, postId: arguments.postId, commentId: arguments.commentId, pageCollectionId: arguments.pageCollectionId})>

			<!--- Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/. --->

			<!--- ************************************ Error checking ************************************ --->

			<!--- Allowed mime types. --->
			<cfset acceptedMimeTypes = {
			'video/mp4': {extension: 'mp4'},
			'video/webm': {extension: 'webm'},
			'video/ogg': {extension: 'ogg'},
			'video/quicktime': {extension: 'mov'},
			'video/mpeg': {extension: 'mpg'}
			}>

			<!--- Reject anything over 100MB. Enclosure videos are short instructional/demo clips shown at the top
			of a post, not primary video content - the biggest video ever legitimately uploaded on this site so far
			is ~16MB (weekndStarBoy1.mp4, in enclosures/videos), so 100MB leaves generous headroom for a longer or
			less-compressed clip while still ruling out someone uploading a raw/uncompressed capture or a full movie
			file by mistake. cffile has no attribute to reject a file by size before it uploads, so this check runs
			AFTER the file lands in the temp directory (see the loop below) - the CF Administrator's own Server
			Settings > Request Tuning > "Maximum size of post data" is the real first line of defense against a
			truly enormous request, and should be set there too as a blanket ceiling across every upload endpoint,
			not just this one. --->
			<!--- Now sourced from Blog Options > Media Uploads (default 100MB) instead of a hardcoded constant, so each
		site can tune it without a code change. --->
		<cfset videoMaxFileSizeBytes = application.BlogOptionDbObj.getVideoMaxFileSizeMB() * 1024 * 1024>

			<!--- Put this in a catch block --->
			<cftry>

				<!--- Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't  use it. --->
				<cffile
					action="uploadAll"
					accept="#structKeyList(acceptedMimeTypes)#"
					strict="true"
					destination="#getTempDirectory()#"
					mode = "644"
					nameconflict="overwrite"
					result="UploadObj">
					
				<cfcatch type="any">
					<!--- File is not written to disk if error is thrown  --->
					<!--- Prevent zero length files --->
					<cfif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Zero length file</li>">
					<!--- Prevent invalid file types --->
					<cfelseif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>">
					<!--- Prevent empty form field --->
					<cfelseif findNoCase( "did not contain a file.", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Empty form</li>">
					<!--- Catch all other errors --->
					<cfelse>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>">
					</cfif>
				</cfcatch>
			</cftry>

			<cfset debugTraceLocal("uploadVideo:afterFileUpload", {error: error, errorMessage: errorMessage, fileCount: (isDefined("UploadObj") ? arrayLen(UploadObj) : -1)})>

			<!--- *********** If there were no errors, move the video to the desired destination  ************ --->
			<cfif not error>

				<!--- There can be one or more videos. Loop through the video array provided by cffile --->
				<cfloop array="#UploadObj#" item="video">

					<!--- Reject an oversized video now, before it ever reaches the permanent enclosures/videos
					folder - delete the temp copy and bail out with a proper error response rather than silently
					moving/DB-recording a huge file. --->
					<cfif video.fileSize gt videoMaxFileSizeBytes>
						<cffile action="delete" file="#video.ServerDirectory#/#video.ServerFile#">
						<cfset response = {}>
						<cfset response["errorMessage"] = "<ul><li>Video is too large (" & numberFormat(video.fileSize / 1024 / 1024, "0.0") & "MB). The maximum allowed size is " & (videoMaxFileSizeBytes / 1024 / 1024) & "MB.</li></ul>">
						<cfset debugTraceLocal("uploadVideo:tooLarge", {fileSize: video.fileSize, maxBytes: videoMaxFileSizeBytes})>
						<cfif application.serverProduct eq 'Lucee'>
							<cfreturn response>
						<cfelse>
							<cfreturn serializeJSON(response)>
						</cfif>
					</cfif>

					<!--- Determine the mime type --->
					<cfset mimeType = fileGetMimeType( video.ServerDirectory & '/' & video.ServerFile, true )>

					<!--- Set our final destination. --->
					<cfset destination = expandPath("#application.baseUrl#/enclosures/videos/")>
					
					<!--- Move the file to the final destination. --->
					<cffile 
						action="move"
						source="#video.serverDirectory#/#video.serverFile#"
						destination="#destination#" 
						mode="644">
						
					<!--- Get the full path and the name of the file --->
					<cfset videoUrl = application.baseUrl & "/enclosures/videos/" & video.serverFile>
						
					<!--- See if the enclosure record already exists --->
					<cfif len(arguments.postId)>
						<cfinvoke component="#application.blog.media#" method="getPostEnclosureMediaIdByUrl" returnvariable="mediaId">
							<cfinvokeargument name="postId" value="#arguments.postId#">
							<cfinvokeargument name="mediaUrl" value="#videoUrl#">
						</cfinvoke>
					<cfelseif len(arguments.pageCollectionId)>
						<cfinvoke component="#application.blog.media#" method="getPageCollectionEnclosureMediaIdByUrl" returnvariable="mediaId">
							<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#">
							<cfinvokeargument name="mediaUrl" value="#videoUrl#">
						</cfinvoke>
					<cfelse>
						<!--- This is a comment. Set the mediaId to 0 to insert a new record.--->
						<cfset mediaId = 0>
					</cfif>

					<cfset debugTraceLocal("uploadVideo:mediaIdLookup", {existingMediaId: mediaId, videoUrl: videoUrl})>

					<!--- Insert the record to the database. --->
					<cfif mediaId eq 0>
						<cfinvoke component="#application.blog.media#" method="insertMediaRecord" returnvariable="mediaId">
							<cfif len(arguments.postId)>
								<cfinvokeargument name="postId" value="#arguments.postId#" />
							</cfif>
							<cfif len(arguments.commentId)>
								<cfinvokeargument name="commentId" value="#arguments.commentId#" />
							</cfif>
							<cfif len(arguments.pageCollectionId)>
								<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
							</cfif>
							<cfinvokeargument name="mediaPath" value="#destination & "\" & video.serverFile#" />
							<cfinvokeargument name="mediaUrl" value="#videoUrl#" />
							<cfinvokeargument name="MediaThumbnailUrl" value="" />
							<cfinvokeargument name="mediaTitle" value="" />
							<cfinvokeargument name="mediaType" value="#arguments.mediaType#" />
							<cfinvokeargument name="mimeType" value="#mimeType#" />
							<cfif arguments.mediaProcessType eq 'enclosure'>
								<cfinvokeargument name="enclosure" value="true" />
							<cfelse>
								<cfinvokeargument name="enclosure" value="false" />
							</cfif>
							<cfinvokeargument name="mediaHeight" value="" />
							<cfinvokeargument name="mediaWidth" value="" />
							<cfinvokeargument name="mediaSize" value="#video.filesize#" />
						</cfinvoke>
						<cfset response[ "mediaAction" ] = "insert" />
						<cfset debugTraceLocal("uploadVideo:insertMediaRecord:done", {newMediaId: mediaId, postId: arguments.postId})>
					<cfelse>
						<!--- Update the existing record --->
						<cfinvoke component="#application.blog.media#" method="updateMediaRecord" returnvariable="mediaId">
							<cfinvokeargument name="mediaId" value="#mediaId#" />
							<cfif len(arguments.postId)>
								<cfinvokeargument name="postId" value="#arguments.postId#" />
							</cfif>
							<cfif len(arguments.commentId)>
								<cfinvokeargument name="commentId" value="#arguments.commentId#" />
							</cfif>
							<cfif len(arguments.pageCollectionId)>
								<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
							</cfif>
							<cfinvokeargument name="mediaPath" value="#destination & "\" & video.serverFile#" />
							<cfinvokeargument name="mediaUrl" value="#videoUrl#" />
							<cfinvokeargument name="MediaThumbnailUrl" value="" />
							<cfinvokeargument name="mediaTitle" value="" />
							<cfinvokeargument name="mediaType" value="#arguments.mediaType#" />
							<cfinvokeargument name="mimeType" value="#mimeType#" />
							<cfif arguments.mediaProcessType eq 'enclosure'>
								<cfinvokeargument name="enclosure" value="true" />
							<cfelse>
								<cfinvokeargument name="enclosure" value="false" />
							</cfif>
							<cfinvokeargument name="mediaHeight" value="" />
							<cfinvokeargument name="mediaWidth" value="" />
							<cfinvokeargument name="mediaSize" value="#video.filesize#" />
						</cfinvoke>
						<cfset response[ "mediaAction" ] = "update" />
						<cfset debugTraceLocal("uploadVideo:updateMediaRecord:done", {updatedMediaId: mediaId, postId: arguments.postId})>
					</cfif>

				</cfloop><!---<cfloop array="#UploadObj#" item="video">--->

				<!--- Create a new location struct with the new video URL. Also include the new mediaId. This is needed as we have not yet saved the comment when the video is uploaded. --->
				<cfset response[ "postId" ] = arguments.postId />
				<cfset response[ "mediaId" ] = mediaId />
				<cfset response[ "location" ] = videoUrl />
				<cfset debugTraceLocal("uploadVideo:response", response)>
			<cfelse><!---<cfif not error>--->
				<!--- Serialize our error list --->
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
			</cfif><!---<cfif not error>--->
		<cfelse><!---<cfif application.Udf.isLoggedIn()>--->
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
			
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
				
	</cffunction>
				
	<cffunction name="saveExternalMediaEnclosure" access="remote" output="false" returnformat="json"
			hint="We need to update the database when an external image is added to an enclosure. Note: this function is called whenever media is placed into the tinymce editor, even if there was just a successfull image upload. We are doing this as we don't know every event that is taking place in the image editor- there are multiple things that can happen with an image, it can be changed, a link can be made, etc. We need to check to see if the mediaId exists and see if the image is the same as the current mediaId record, if it exists, to determine whether to update the database or not. And if the image was not modified, we may not do anything at all.">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="mediaId" type="string" default="" required="false" hint="Pass in the mediaId if available.">
		<cfargument name="externalUrl" type="string" default="" required="true" hint="What is the external URL?">
		<cfargument name="mimeType" default="" required="false" hint="Pass in the mime type if available">
		<cfargument name="postId" default="" required="false">
		<cfargument name="themeId" default="" required="false">
		<cfargument name="pageCollectionId" default="" required="false">
		<cfargument name="mediaType" default="image" required="false" hint="Either image or video">
		<cfargument name="imageType" default="image" required="false" hint="Used to determine the image type when updating a user profile image or a theme type image. Only used for users and themes">
		<cfargument name="videoProvider" default="" required="false" hint="The video provider (i.e. Google (Google YouTube Redirect), Microsoft Stream, VideoPress, Vimeo or YouTube). In this version, we are only supporting Vimeo and YouTube, but I will add support for other video providers in the future.">
		<cfargument name="providerVideoId" default="" required="false" hint="The providers video Id (i.e. the Vimeo or YouTube Id)">
		<cfargument name="selectorId" default="" required="false" hint="We need to know where this request is being posted from to determine the logic as necessary.">
		<!--- Arguments that are not used but required after the May 13th 2025 update --->
		<cfargument name="invokedArguments" default="" required="false" hint="This is not used but required after the May 13 2025 CF update">
		<cfargument name="template" default="" required="false" hint="This is not used but required after the May 13 2025 CF update">
			
		<!--- Default params --->
		<cfparam name="imageHeight" default="" type="string">
		<cfparam name="imageWidth" default="" type="string">
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<cfset debug = false>
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
		
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!---<cfoutput>arguments.externalUrl: #arguments.externalUrl#</cfoutput>--->
			
		<cfif application.Udf.isLoggedIn()>
			
			<!--- If the mediaId was not passed in, and we are dealing with a post (or a page collection), see if the record already exists --->
			<cfif not len(arguments.mediaId) and len(arguments.postId)>
				<cfinvoke component="#application.blog.media#" method="getPostEnclosureMediaIdByUrl" returnvariable="arguments.mediaId">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="mediaUrl" value="#arguments.externalUrl#">
				</cfinvoke>
			<cfelseif not len(arguments.mediaId) and len(arguments.pageCollectionId)>
				<cfinvoke component="#application.blog.media#" method="getPageCollectionEnclosureMediaIdByUrl" returnvariable="arguments.mediaId">
					<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#">
					<cfinvokeargument name="mediaUrl" value="#arguments.externalUrl#">
				</cfinvoke>
			</cfif>
					
			<cfif len(arguments.mimeType)>
				<cfset mimeType = arguments.mimeType>
			<cfelse>		
				<!--- Try to get the mime type. It may not be available due to a 403 forbidden error. --->
				<cftry>
					<cfhttp method="get" URL="#arguments.externalUrl#">
					<cfset mimeType = cfhttp.mimeType>
					<cfcatch type="any">
						<cfset mimeType = "">
					</cfcatch>
				</cftry>
			</cfif>
				
			<!--- Update the user or theme record. The selectorId for a post is 'enclosureEditor'. Profile pictures and theme oriented images Theme use the image uploader ('imageUploadEditor') --->
			<cfif arguments.selectorId neq "" and arguments.selectorId eq 'imageUploadEditor'>
				<!--- Handle the profile picture and update the user table. --->
				<cfif imageType eq 'profilePicture'>
					<cfinvoke component="#application.blog.users#" method="saveUserProfileImage" returnvariable="userId">
						<cfinvokeargument name="userId" value="#arguments.userId#" />
						<cfinvokeargument name="profilePicture" value="#arguments.externalUrl#" />
					</cfinvoke>
				<!--- Page Collection hero image - a plain field on the PageCollection entity, same shape as the theme case below. --->
				<cfelseif imageType eq 'pageCollectionHero'>
					<cfinvoke component="#application.blog.pageCollections#" method="savePageCollectionHeroImage">
						<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
						<cfinvokeargument name="heroImageUrl" value="#arguments.externalUrl#" />
					</cfinvoke>
				<!--- All of the other images used by the imageUploadEditor are theme oriented --->
				<cfelse><!---<cfif imageType eq 'profilePicture'>--->
					<cfinvoke component="#application.blog.themes#" method="saveThemeSettingImage" returnvariable="themeId">
						<cfinvokeargument name="themeId" value="#arguments.themeId#" />
						<cfinvokeargument name="imageType" value="#arguments.imageType#" />
						<cfinvokeargument name="externalURL" value="#arguments.externalUrl#" />
					</cfinvoke>
				</cfif><!---<cfif imageType eq 'profilePicture'>--->
					
			<!--- Update the current media record with the URL of the video cover. --->
			<cfelseif arguments.selectorId neq "" and arguments.selectorId eq 'videoCoverEditor'>
				<!--- Get the mediaId for this enclosure. --->
				<cfif not len(arguments.mediaId)>
					<cfset arguments.mediaId = application.blog.media.getEnclosureMediaIdByPostId(arguments.postId)>
				</cfif>
					
				<cfinvoke component="#application.blog.media#" method="updateMediaRecord" returnvariable="mediaId">
					<cfinvokeargument name="postId" value="#arguments.postId#" />
					<cfinvokeargument name="mediaId" value="#arguments.mediaId#" />
					<cfinvokeargument name="mediaVideoCoverUrl" value="#arguments.externalUrl#" />
				</cfinvoke>
			
			<!--- Insert a new media record into the database. --->
			<cfelse><!---<cfif arguments.selectorId and arguments.selectorId eq 'videoCoverEditor'>--->
				
				<!--- Get the mediaType by the provider argument. This will return either 'Video - YouTube URL' or 'Video - Vimeo URL' at this time --->
				<cfif len(arguments.videoProvider)>
					<cfinvoke component="#application.blog.media#" method="getMediaTypeByVideoProvider" returnvariable="mediaTypeStrId">
						<cfinvokeargument name="provider" value="#arguments.videoProvider#">
					</cfinvoke>
				<cfelse>
					<cfset mediaTypeStrId = arguments.mediaType>
				</cfif>
					
				<!--- If the mediaId is present, see if the URL is different than the current URL in the media table. --->
				<cfif len(arguments.mediaId)>
					
					<!--- Get the URL if available from the media table --->
					<cfset mediaUrl = application.blog.media.getMediaUrlByMediaId(arguments.mediaId)>
						
					<cfif debug>
						Debugging:<br/>
						<cfoutput>
							Updating mediaId #mediaId#<br/>
							arguments.videoProvider: #arguments.videoProvider#<br/>
							mediaTypeStrId: #mediaTypeStrId#<br/>
							mediaUrl: #mediaUrl#<br/> 
							externalUrl: #externalUrl#<br/> 
							findNoCase(mediaUrl, externalUrl): #findNoCase(externalUrl, mediaUrl)#<br/>
						</cfoutput>
					</cfif>
						
					<!--- If the media record was found... --->
					<cfif len(mediaUrl)>
						<!--- Are the URL's the same? --->
						<cfif findNoCase(externalUrl, mediaUrl)>
							<!--- No need to insert a record --->
							<cfset insertMediaTable = false>
							<!--- don't update the media table. It is the same URL. --->
							<cfset updateMediaTable = false>
						<cfelse>
							<!--- don't insert a record --->
							<cfset insertMediaTable = false>
							<!--- Update the media table as the URL's are not the same. --->
							<cfset updateMediaTable = true>
						</cfif>
					<cfelse><!---<cfif len(mediaUrl)>--->
						<!--- Insert the record --->
						<cfset insertMediaTable = true>
						<cfset updateMediaTable = false>
					</cfif><!---<cfif len(mediaUrl)>--->
						
				<cfelse><!---<cfif len(arguments.mediaId)>--->
					
					<!--- See if the media record exists via the externalUrl. This only occurs when the mediaId is not passed. --->
					<cfset arguments.mediaId = application.blog.media.getMediaIdByMediaUrl(arguments.externalUrl)>
					
					<cfif len(arguments.mediaId)>
						<!--- Update the record --->
						<cfset insertMediaTable = false>
						<cfset updateMediaTable = true>
					<cfelse>
						<!--- Insert the record --->
						<cfset insertMediaTable = true>
						<cfset updateMediaTable = false>	
					</cfif>
				
				</cfif><!---<cfif len(arguments.mediaId)>--->
						
				<cfif debug>
					<cfoutput>
					Debugging: insertMediaTable: #insertMediaTable#<br/>
					updateMediaTable: #updateMediaTable#<br/>
					</cfoutput>
				</cfif>
				
				<!--- Insert the record if the mediaId was not passed in. --->
				<cfif insertMediaTable>
					
					<!--- Insert the record to the database. --->
					<cfinvoke component="#application.blog.media#" method="insertMediaRecord" returnvariable="mediaId">
						<cfif len(arguments.postId)>
							<cfinvokeargument name="postId" value="#arguments.postId#" />
						</cfif>
						<cfif len(arguments.pageCollectionId)>
							<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
						</cfif>
						<cfinvokeargument name="mediaPath" value="" />
						<cfinvokeargument name="mediaUrl" value="#externalUrl#" />
						<cfinvokeargument name="MediaThumbnailUrl" value="" />
						<cfinvokeargument name="mediaTitle" value="" />
						<cfinvokeargument name="mediaType" value="#mediaTypeStrId#" />
						<!--- The mime type may not be available --->
						<cfif len(mimeType)>
							<cfinvokeargument name="mimeType" value="#mimeType#" />
						</cfif>
						<!--- This is *not* an enlosure if it is coming from the post editor. --->
						<cfif selectorId neq 'postEditor'>
							<cfinvokeargument name="enclosure" value="true" />
						<cfelse>
							<cfinvokeargument name="enclosure" value="false" />
						</cfif>
						<cfinvokeargument name="mediaHeight" value="#imageHeight#" />
						<cfinvokeargument name="mediaWidth" value="#imageWidth#" />
						<cfinvokeargument name="mediaSize" value="" />
						<cfinvokeargument name="providerVideoId" value="#arguments.providerVideoId#" />
					</cfinvoke>

				<cfelse><!---<cfif insertMediaTable>--->

					<cfif updateMediaTable>
						<!--- Update the record to the database. --->
						<cfinvoke component="#application.blog.media#" method="updateMediaRecord" returnvariable="mediaId">
							<cfif len(arguments.postId)>
								<cfinvokeargument name="postId" value="#arguments.postId#" />
							</cfif>
							<cfif len(arguments.pageCollectionId)>
								<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
							</cfif>
							<cfinvokeargument name="mediaId" value="#arguments.mediaId#" />
							<cfinvokeargument name="mediaPath" value="" />
							<cfinvokeargument name="mediaUrl" value="#externalUrl#" />
							<cfinvokeargument name="MediaThumbnailUrl" value="" />
							<cfinvokeargument name="mediaTitle" value="" />
							<cfinvokeargument name="mediaType" value="#mediaTypeStrId#" />
							<!--- The mime type may not be available --->
							<cfinvokeargument name="mimeType" value="#mimeType#" />
							<!--- This is *not* an enlosure if it is coming from the post editor. --->
							<cfif selectorId neq 'postEditor'>
								<cfinvokeargument name="enclosure" value="true" />
							<cfelse>
								<cfinvokeargument name="enclosure" value="false" />
							</cfif>
							<cfinvokeargument name="mediaHeight" value="#imageHeight#" />
							<cfinvokeargument name="mediaWidth" value="#imageWidth#" />
							<cfinvokeargument name="mediaSize" value="" />
							<cfinvokeargument name="providerVideoId" value="#arguments.providerVideoId#" />
						</cfinvoke>
					</cfif><!---<cfif updateMediaTable>--->
				</cfif><!---<cfif insertMediaTable>--->

				<!--- Same HeroImageUrl sync as uploadImage's equivalent branch, for the external-URL (paste a link)
				version of this same upload. --->
				<cfif len(arguments.pageCollectionId) and arguments.mediaType eq 'image'>
					<cfinvoke component="#application.blog.pageCollections#" method="savePageCollectionHeroImage">
						<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#" />
						<cfinvokeargument name="heroImageUrl" value="#externalUrl#" />
					</cfinvoke>
				</cfif>

			</cfif><!---<cfif arguments.selectorId and arguments.selectorId eq 'videoCoverEditor'>--->
			
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
				
		<!--- Prepare the response object --->
		<cfset response[ "postId" ] = arguments.postId />
    	<cfset response[ "mediaId" ] = arguments.mediaId />
		<cfset response[ "externalUrl" ] = arguments.externalUrl />
					
		<!--- Return it --->
		<cfif application.serverProduct eq 'Lucee'>
			<!--- Do not serialize the response --->
			<cfreturn response>
		<cfelse>
			<!--- Serialize the response --->
			<cfset serializedResponse = serializeJSON( response ) />
		</cfif>
	</cffunction>
				
	<cffunction name="removeMediaEnclosure" access="remote" output="false" returnformat="json"
			hint="This removes any existing post (or page collection) enclosures from the database">
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="postId" default="" required="false" hint="Mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" default="" required="false" hint="Pass in when removing a Page Collection's hero enclosure instead of a Post's">
		<!--- 2026-10-16: the editor sends template=enclosureImageEditor in the address, and Adobe ColdFusion refuses an argument a remote
		function doesn't declare - so removing a picture always failed there (a JSON error in the editor). --->
		<cfargument name="template" default="" required="false" hint="Which window called this (not used).">
		
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<cfset debug = false>
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
		
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<!---<cfoutput>arguments.externalUrl: #arguments.externalUrl#</cfoutput>--->
			
		<cfif application.Udf.isLoggedIn()>

			<cftransaction>
				<cfif len(arguments.postId)>
					<!--- Load the entity. --->
					<cfset PostDbObj = entityLoad("Post", { postId = arguments.postId }, "true" )>
					<!--- Set the enclosure media ref to null --->
					<cfset PostDbObj.setEnclosureMedia(javaCast("null",""))>
					<!--- Save the Post. --->
					<cfset EntitySave(PostDbObj)>
				<cfelseif len(arguments.pageCollectionId)>
					<cfset PageCollectionDbObj = entityLoad("PageCollection", { pageCollectionId = arguments.pageCollectionId }, "true" )>
					<cfset PageCollectionDbObj.setEnclosureMedia(javaCast("null",""))>
					<cfset EntitySave(PageCollectionDbObj)>
				</cfif>
			</cftransaction>
			<!--- The public collection pages are cached - clear them so the removed hero doesn't keep showing. --->
			<cfif len(arguments.pageCollectionId)>
				<cfset application.blog.flushGalaxieCache('pageCollection')>
			<!--- And a post's page and the card listings (2026-10-16): until now the removed picture kept showing on the site until the cache was refreshed. --->
			<cfelseif isValid("integer", arguments.postId)>
				<cfset application.blog.flushGalaxieCache(type = "post", postId = val(arguments.postId))>
			</cfif>

			<cfreturn len(arguments.postId) ? arguments.postId : arguments.pageCollectionId>
		<cfelse>
			<cfreturn 0>
		</cfif>

	</cffunction>

	<!---******************************************************************************************************
		File functions
	*******************************************************************************************************--->
				
	<cffunction name="uploadFile" access="remote" output="false" returnformat="json"
			hint="This function uploads and processes files. At the moment, it is only used for webVtt files"><!---returnformat="json" --->
		<cfargument name="csrfToken" required="yes" default="" hint="Pass in the csrfToken">
		<cfargument name="fileType" type="string" default="" required="false" hint="What files are we processing? This string determines how to process the file.">
		<cfargument name="mediaId" default="" required="false">
		<cfargument name="postId" default="" required="false">
		<!--- Some images may not have a comment (ie a post) --->
		<cfargument name="commentId" default="" required="false">
		
		<cfset debug = false>
		<!--- Save a list of actions taken --->
		<cfparam name="fileActions" default="">
		
		<!--- Error params --->
		<cfparam name="error" default="false" type="boolean">
		<cfparam name="errorMessage" default="" type="string">
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>
		
			<!--- Note: this function follows the best practices given by http://learncfinaweek.com/course/index/section/Security/item/File_Uploads/. ---> 
			
			<!--- ************************************ Error checking ************************************ --->
			<cfif arguments.fileType eq 'webVttFile'>
				<!--- Allowed mime types. --->
				<cfset acceptedMimeTypes = {
				'text/vtt': {extension: 'vtt'}
				}>
			</cfif>

			<!--- Put this in a catch block --->
			<cftry>
				
				<!--- Upload all of the files to ColdFusion's temporary directory and then check the file(s) before we upload them to our permanent destination. The file field name may vary here, its different for the uppy (ie. files[]) and tinymce (ie file) interfaces, so don't use it. --->
				<cffile 
					action="uploadAll" 
					accept="#structKeyList(acceptedMimeTypes)#"
					strict="true" 
					destination="#getTempDirectory()#" 
					nameconflict="overwrite"
					mode = "644"
					result="UploadObj">
					
				<cfcatch type="any">
					<!--- File is not written to disk if error is thrown  --->
					<!--- Prevent zero length files --->
					<cfif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Zero length file</li>">
					<!--- Prevent invalid file types --->
					<cfelseif findNoCase( "No data was received in the uploaded", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>The MIME type or the Extension of the uploaded file</li>">
					<!--- Prevent empty form field --->
					<cfelseif findNoCase( "did not contain a file.", cfcatch.message )>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Empty form</li>">
					<!--- Catch all other errors --->
					<cfelse>
						<cfset error = true>
						<cfset errorMessage = errorMessage & "<li>Unhandled File Upload Error: #cfcatch.message#</li>">
					</cfif>
				</cfcatch>
			</cftry>
							
			<!--- *********** If there were no errors, move the image to the desired destination  ************ --->
			<cfif not error>
					
				<!--- There can be one or more files. Loop through the image array provided by cffile --->
				<cfloop array="#UploadObj#" item="file">
					
					<!--- Determine the mime type --->
					<cfset mimeType = fileGetMimeType( file.ServerDirectory & '/' & file.ServerFile, true )>

					<!--- Set our final destination. --->
					<cfif arguments.fileType eq 'webVttFile'>
						<cfset destination = expandPath("#application.baseUrl#/enclosures/videos/")>
					</cfif>
					
					<!--- Move the file to the final destination. --->
					<cffile 
						action="move"
						source="#file.serverDirectory#/#file.serverFile#"
						destination="#destination#" 
						mode="644">
						
					<!--- Get the full path and the name of the file --->
					<cfset fileUrl = application.baseUrl & "/enclosures/videos/" & file.serverFile>
					<!--- Get the mediaId for this enclosure. --->
					<cfset mediaId = application.blog.media.getEnclosureMediaIdByPostId(arguments.postId)>
					<!--- Read the file. We will pass back the WebVtt file contents back to the editor --->
					<cffile action="read" file="#expandPath(fileUrl)#" variable="fileContent">
						
					<!--- Update the MediaVideoVttFileUrl column in the media table with the location --->
					<cfinvoke component="#application.blog.media#" method="updateMediaRecord" returnvariable="updateMedia">
						<cfinvokeargument name="mediaId" value="#mediaId#">
						<cfinvokeargument name="mediaVideoVttFileUrl" value="#fileUrl#">
					</cfinvoke>

				</cfloop><!---<cfloop array="#UploadObj#" item="image">--->
					
				<!--- Create a new location struct with the new image URL, the new mediaId, and all of the actions that were taken. This is needed as we have not yet saved the comment when the image is uploaded, and we want to diaply our actions to the user on success. --->
				<cfset fileUrlString = { location="#fileUrl#", mediaId="#mediaId#", fileContent="#fileContent#" }>
				
				<!--- Return the structure with the image back to the client --->
				<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
				<cfif application.serverProduct eq 'Lucee'>
					<cfset thisResponse = fileUrlString />
				<cfelse>
					<cfset thisResponse = serializeJSON( fileUrlString ) />
				</cfif>

				<cfreturn thisResponse>
			<cfelse>
				<!--- Serialize our error list --->
				<cfset response[ "errorMessage" ] = "<ul>" & errorMessage & "</ul>" />
				<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
				<cfif application.serverProduct eq 'Lucee'>
					<cfset thisResponse = response />
				<cfelse>
					<cfset thisResponse = serializeJSON( response ) />
				</cfif>

				<cfreturn thisResponse>
			</cfif>
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
			<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
			<cfif application.serverProduct eq 'Lucee'>
				<cfset thisResponse = response />
			<cfelse>
				<cfset thisResponse = serializeJSON( response ) />
			</cfif>
			
			<cfreturn thisResponse>
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

	</cffunction>
				
	<cffunction name="saveFile" access="remote" output="false" returnformat="json"
			hint="Saves a file on the server from the contents of a tinymce editor">
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="file" type="string" default="" required="true" hint="Pass in the path to the file location">
		<cfargument name="fileContent" default="" required="true" hint="Pass in the content that will be used to generate the file">
		<cfargument name="fileType" type="string" default="" required="true" hint="What is the file type?">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
				
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>
		
			<!--- Only caption files (.vtt) inside this blog's folder (2026-10-14). --->
			<cfif arguments.fileType eq 'webVtt' and lCase(listLast(arguments.file, ".")) eq "vtt" and not find("..", arguments.file)
				and left(arguments.file, len(application.baseUrl) + 1) eq application.baseUrl & "/">
				<!--- Load JSoup to convert the html to text --->
				<cfinvoke component="#application.jsoupComponentPath#" method="jsoupConvertHtmlToText2" returnvariable="jsoupWholeText">
					<cfinvokeargument name="html" value="#arguments.fileContent#">
				</cfinvoke>

				<!--- Write the file with the new text. The new lines should be preserved --->
				<cffile action="write" file="#expandPath(arguments.file)#" output="#jsoupWholeText#" mode="777"  attributes="normal">
			</cfif>

			<cfreturn true>
				
		</cfif>

	</cffunction>
				
	<!---******************************************************************************************************
		Map functions
	*******************************************************************************************************--->
				
	<cffunction name="saveMap" access="remote" output="false" returnformat="json"
			hint="This function saves the address and waypoints when creating a map route"><!---returnformat="json" --->
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="isEnclosure" default="true" required="true">
		<cfargument name="postId" default="" required="false" hint="Mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" default="" required="false" hint="Pass in when this map is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="mapId" default="" required="false">
		<cfargument name="mapType" default="" required="true" hint="This is also known as the Map Style when using Azure Maps">
		<cfargument name="mapZoom" default="" required="true">
		<cfargument name="mapAddress" required="true" default="">
		<cfargument name="mapCoordinates" required="true" default="">
		<!--- Optional args --->
		<cfargument name="latitude" required="false" default="">
		<cfargument name="longitude" required="false" default="">
		<cfargument name="provider" default="Azure Maps" required="false">
		<cfargument name="customMarker" required="false" default="">
		<cfargument name="outlineMap" required="false" default="false">
			
		<!--- Set the default response object.--->
		<cfset response = {} />
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>
			
			<cftry>
			
				<cfinvoke component="#application.blog.media#" method="saveMap" returnvariable="mapId">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#">
					<cfinvokeargument name="mapId" value="#arguments.mapId#">
					<cfinvokeargument name="mapType" value="#arguments.mapType#">
					<cfinvokeargument name="mapZoom" value="#arguments.mapZoom#">
					<cfinvokeargument name="mapAddress" value="#arguments.mapAddress#">
					<cfinvokeargument name="mapCoordinates" value="#arguments.mapCoordinates#">
					<cfinvokeargument name="latitude" value="#arguments.latitude#">
					<cfinvokeargument name="longitude" value="#arguments.longitude#">
					<cfinvokeargument name="isEnclosure" value="#arguments.isEnclosure#">
					<cfinvokeargument name="provider" value="#arguments.provider#">
					<cfinvokeargument name="customMarker" value="#arguments.customMarker#">
					<cfinvokeargument name="outlineMap" value="#arguments.outlineMap#">
				</cfinvoke>
				<!--- The public collection pages are cached - clear them so the new map shows. --->
				<cfif len(arguments.pageCollectionId)>
					<cfset application.blog.flushGalaxieCache('pageCollection')>
				</cfif>

				<!--- Pass back the map and post id (or page collection id)--->
				<cfset response[ "postId" ] = #arguments.postId# />
				<cfset response[ "pageCollectionId" ] = #arguments.pageCollectionId# />
				<cfset response[ "mapId" ] = #arguments.mapId# />
				<cfset response[ "success" ] = true />

				<cfcatch type="any">
					<!--- Serialize our error. saveMap never sets errorMessage, so report the caught message instead of reading an undefined variable. --->
					<!--- Include where the error was raised (the innermost frame) so the popup shows the exact line. --->
					<!--- Some errors arrive with an empty message and no frames, so also report the type and detail, and the first few frames when there are any. --->
					<cfset errorLocation = "">
					<cfloop from="1" to="#min(3, arrayLen(cfcatch.tagContext))#" index="frameIndex">
						<cfset errorLocation = errorLocation & "<li>" & cfcatch.tagContext[frameIndex].template & " line " & cfcatch.tagContext[frameIndex].line & "</li>">
					</cfloop>
					<cfset response[ "errorMessage" ] = "<ul><li>Type: " & cfcatch.type & "</li><li>Message: " & cfcatch.message & "</li><li>Detail: " & cfcatch.detail & "</li>" & errorLocation & "</ul>" />
					<!--- Also write the details to the Galaxie error log so they can be read from the server, not only from the popup. --->
					<cflog file="galaxieBlogErrors" type="error" text="saveMap failed: #cfcatch.type# | #cfcatch.message# | #cfcatch.detail# | #errorLocation#">
				</cfcatch>
			</cftry>
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->

		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>

		<cfreturn thisResponse>

	</cffunction>

	<cffunction name="saveMapRoute" access="remote" output="false" returnformat="json"
			hint="This function saves the address and waypoints when creating a map route"><!---returnformat="json" --->
		<cfargument name="csrfToken" default="" required="true">
		<cfargument name="postId" default="" required="false" hint="Mutually exclusive with pageCollectionId">
		<cfargument name="pageCollectionId" default="" required="false" hint="Pass in when this map route is a Page Collection's hero enclosure instead of a Post's">
		<cfargument name="mapId" default="" required="false">
		<cfargument name="mapRouteId" default="" required="false">
		<cfargument name="isEnclosure" default="true" required="false">
		<cfargument name="provider" default="Azure Maps" required="false">
		<cfargument name="locationGeoCoordinates" default="" required="true" hint="This is a sting that has the location, latitude and longitude separated by underscores and the rows are separated using a colon (ie Seattle_xxx_xxx:Bellevue_xxx_xxx:Denver_xxx_xxx)">
		<cfargument name="mapZoom" default="" required="false">
		<cfargument name="mapType" default="" required="false" hint="This is also known as the Map Style when using Azure Maps">
			
		<!--- Verify the token --->
		<cfif (not isdefined("arguments.csrfToken")) or (not verifyCsrfToken(arguments.csrfToken))>
			<!--- Set the response --->
			<cfset response = "Invalid token">
			<!--- Return it --->
			<cfif application.serverProduct eq 'Lucee'>
				<!--- Do not serialize the response --->
				<cfreturn response>
			<cfelse>
				<!--- Serialize the response --->
				<cfset serializedResponse = serializeJSON( response ) />
				<!--- Send the response back to the client. --->
				<cfreturn serializedResponse>
			</cfif>	
			<!--- Abort the process if the token is not validated. --->
			<cfabort>
		</cfif>
			
		<!--- Secure this function. This will abort the page and set a 403 status code if the user is not logged in --->
		<cfset secureFunction('AssetEditor,EditComment,EditPost,ReleasePost')>
			
		<cfif application.Udf.isLoggedIn()>
				
			<!--- There is only one provider as of June 2025. Bing Maps retired... --->
			<cfif arguments.provider eq 'Azure Maps'> 

				<cfinvoke component="#application.blog.media#" method="saveMapRoute" returnvariable="mapId">
					<cfinvokeargument name="mapId" value="#arguments.mapId#">
					<cfinvokeargument name="mapRouteId" value="#arguments.mapRouteId#">
					<cfinvokeargument name="postId" value="#arguments.postId#">
					<cfinvokeargument name="pageCollectionId" value="#arguments.pageCollectionId#">
					<cfinvokeargument name="locationGeoCoordinates" value="#arguments.locationGeoCoordinates#">
					<cfinvokeargument name="isEnclosure" value="#arguments.isEnclosure#">
					<cfinvokeargument name="provider" value="Azure Maps">
					<!--- The map type for map routes is 'road_shaded_relief' --->
					<cfinvokeargument name="mapType" value="#arguments.mapType#">
					<cfinvokeargument name="mapZoom" value="#arguments.mapZoom#">
				</cfinvoke>
				<!--- The public collection pages are cached - clear them so the new route shows. --->
				<cfif len(arguments.pageCollectionId)>
					<cfset application.blog.flushGalaxieCache('pageCollection')>
				</cfif>

			</cfif><!---<cfif mapProvider eq 'Azure Maps'>--->

			<!--- Pass back the map and post id (or page collection id)--->
			<cfset response[ "postId" ] = #arguments.postId# />
			<cfset response[ "pageCollectionId" ] = #arguments.pageCollectionId# />
			<cfset response[ "mapId" ] = #arguments.mapId# />
			<cfset response[ "success" ] = true />
			
		<cfelse>
			<cfset response[ "errorMessage" ] = "<ul>Not logged in</ul>" />
		</cfif><!---<cfif application.Udf.isLoggedIn()>--->
			
		<!--- Lucee serializes JSON twice when using it with AJAX. To prevent this, we need to send a serializeData false argument. Only use this when using AJAX with Lucee. --->
		<cfif application.serverProduct eq 'Lucee'>
			<cfset thisResponse = response />
		<cfelse>
			<cfset thisResponse = serializeJSON( response ) />
		</cfif>
			
		<cfreturn thisResponse>
			
	</cffunction>

</cfcomponent>
	
