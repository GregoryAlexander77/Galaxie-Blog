	<cfsilent>
	<!--- Get the custom windows from the db --->
	<cfset getCustomWindows = application.blog.getCustomWindowContent()>
	</cfsilent>
	<!---<cfdump var="#getCustomWindows#">--->

	<!--- Defer this script --->
	<script type="<cfoutput>#scriptTypeString#</cfoutput>">	
		<cfif len(request.galaxieLanguage ?: "")>
		// A page in another language than the blog's main one (5.35, /fr/...): the windows and calls it makes to the blog carry the
		// language, so they answer in it (Application.cfc languageRequest reads ?lang=). A call to a component (.cfc) carries it in a
		// header instead: Adobe ColdFusion refuses a call with an argument the function doesn't have, so ?lang= stopped them all.
		$.ajaxPrefilter(function (options) {
			var u = options.url;
			if (typeof u === "string" && !/[?&]lang=/.test(u) && (u.charAt(0) === "/" || u.indexOf(location.origin + "/") === 0)) {
				if (/\.cfc(\?|\u0023|$)/i.test(u)) {
					options.headers = $.extend({}, options.headers, { "X-Galaxie-Language": "<cfoutput>#encodeForJavaScript(request.galaxieLanguage)#</cfoutput>" });
					return;
				}
				var hash = u.indexOf("\u0023") >= 0 ? u.substring(u.indexOf("\u0023")) : "";
				u = hash ? u.substring(0, u.indexOf("\u0023")) : u;
				options.url = u + (u.indexOf("?") < 0 ? "?" : "&") + "lang=<cfoutput>#encodeForJavaScript(encodeForUrl(request.galaxieLanguage))#</cfoutput>" + hash;
			}
		});
		</cfif>
		<cfsilent>
		//**************************************************************************************************************
		// Standard listener scripts (custom windows are down the page a bit)
		// Scripts to listen to the URL to determine if we should perform any action after the page loads.
		//**************************************************************************************************************
		
		<!--- We are using this now to open the comments section when a recent comment entry was clicked. I want this to be elegant and seemless as possible to gently expand the comment section.
		Notes: Raymond (et-al) have developed a creative way to hide the URL properties. We are looking for a URL arg 'alias' containing 'Add-comment-interface', and we are getting the 'entry' URL argument as the postId. --->
		</cfsilent>
		<cfif postFound and isDefined("URL.alias")>
		showComment(<cfoutput>'#getPost[1]['PostId']#'</cfoutput>);

		// When we show the comments, we need to change the down arrow to an up arrow, and expand the comments div.
		function showComment(postId){
			// Get the name of the element that we want to change.
			openComment = setTimeout(function(){ 
				// Use a try block. 
				try {
					// Set the elements that we are going to modify.
					var spanElement = "#commentControl" + postId;
					var spanLabelElement = "#commentControlLabel" + postId;
					// Remove the down arrow.
					$(spanElement).removeClass("k-i-sort-desc-sm").addClass('k-i-sort-asc-sm');
					// Add the up arrow.
					$(spanElement).addClass("k-i-sort-asc-sm").addClass('k-i-sort-asc-sm');
					// Change the text of the label
					$(spanLabelElement).text(window.galaxieT ? galaxieT("comments.hide") : "Hide Comments");
					// Expand the table. See 'fx effects' on the Terlik website.
					kendo.fx($("#comment" + postId)).expand("vertical").play();
				} catch(e){
					// Do nothing. There is a style error that occurs on rare occassions but it does not affect the functionality of the site ('Cannot read property 'style' of undefined').
				}
			}, 500);

			// Get the URL fragment in the url. The fragment is the id of the comment.
			var commentIdInUrlFragment = window.location.hash;
			// Remove the pound sign in the fragment. 
			var commentId = commentIdInUrlFragment.replace('#','');
			// If the commentId is found in the URL fragment...
			if (commentId != '') {
				// After the comment section has opened, scroll to the anchor 
				// Scroll to the anchor. We are using a helper function below. The functions args are: anchorScroll(fromObj, toObj, animateSpeed)
				scrollToComment = setTimeout(function(){ 
					//anchorScroll($("html, body"), $("#addCommentButton"), 500);
					// Scroll to the comment location.
					anchorScroll($("html, body"), $("#" + commentId), 500);
				}, 1000);
			}//..if (commentId != '') {
		}//..function showComment(postId){
		</cfif>
					  
		<cfsilent>
		//**************************************************************************************************************
		// Contact form. We want to resuse this contact form for other purposes, so for now, we are using the URL to let the application know to open up the contact form, which is the same form used for adding comments and to subscribe. 
		//**************************************************************************************************************
		<cfscript>
			if (isDefined("URL.contact")) {
				openContactForm = true;
			} else {
				openContactForm = false;
			}
		</cfscript>
		</cfsilent>
		<cfif openContactForm>
		// Open up the contact form.
		createAddCommentSubscribeWindow('', 'contact', <cfoutput>#session.isMobile#</cfoutput>);
		</cfif>
		<cfsilent>
		//**************************************************************************************************************
		// Subscribe
		//**************************************************************************************************************
		<cfscript>
			if (isDefined("URL.subscribe")) {
				openSubscribeForm = true;
			} else {
				openSubscribeForm = false;
			}
		</cfscript>
		</cfsilent>
		<cfif openSubscribeForm>
		// Open up the subscribe form.
		createAddCommentSubscribeWindow('', 'subscribe', <cfoutput>#session.isMobile#</cfoutput>);
		</cfif>
		<cfsilent>
		//**************************************************************************************************************
		// Subscribe Confirmation
		//**************************************************************************************************************
		</cfsilent>
		<cfif isDefined("URL.confirmSubscription") and isDefined("URL.token")>
		confirmSubscription('<cfoutput>#encodeForJavaScript(URL.token)#</cfoutput>');
		</cfif>
		<cfsilent>
		//**************************************************************************************************************
		// Unsubscribe
		//**************************************************************************************************************
		<cfscript>
			if (isDefined("URL.unsubscribe")) {
				openUnsubscribeForm = true;
			} else {
				openUnsubscribeForm = false;
			}
		</cfscript>
		</cfsilent>
		<cfif openUnsubscribeForm>
		// Invoke the unsubscribe script
		unsubscribe();
		</cfif>
		<cfsilent>				  
		//**************************************************************************************************************
		// Search template 
		//**************************************************************************************************************
		</cfsilent>
		<cfif isDefined("URL.search")>
			createSearchWindow();
		</cfif>			  
		<cfsilent>
		//**************************************************************************************************************
		// About template 
		//**************************************************************************************************************
		</cfsilent>
		<cfif isDefined("URL.about")>
			createAboutWindow(1);
		</cfif>
		<cfif isDefined("URL.aboutMe")><!---TODO put in blog owner in admin interface.--->
			createAboutWindow(2);
		</cfif>
		// End listeners.
		
		//*************************************************************************************************************
		// Kendo window scripts
		//*************************************************************************************************************
		
		// Login window (used in the admin area) --_-------------------------------------------------------------------
		function createLoginWindow(){
			// Open up the login window
			createAdminInterfaceWindow(0, 'login');
		}
		
		<cfsilent>
		<!--- The Bio window's title: the blog owner's name (it always said Gregory Alexander before 5.35), looked up once per request, as
		blogContentHtml.cfm does. --->
		<cfscript>
			if (not structKeyExists(request, "galaxieBlogOwnerName")) {
				try {
					blogOwnerRows = application.blog.users.getBlogOwner();
					request.galaxieBlogOwnerName = arrayLen(blogOwnerRows) ? (blogOwnerRows[1]["FullName"] ?: "") : "";
				} catch (any cfcatch) {
					request.galaxieBlogOwnerName = "";
				}
			}
			aboutOwnerTitle = len(request.galaxieBlogOwnerName) ? application.blog.t("author.about", {name: request.galaxieBlogOwnerName}) : application.blog.t("menu.biography");
		</cfscript>
		</cfsilent>
		// About window -----------------------------------------------------------------------------------------------
		function createAboutWindow(Id) {

			// Remove the window if it already exists
			if ($("#aboutWindow").length > 0) {
				$("#aboutWindow").parent().remove();
			}
			
			// Set the window title
			if (Id == 1){
				var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('author.about', {name: application.BlogDbObj.getBlogTitle()}))#"</cfoutput>;
			} else if (Id == 2){
				var windowTitle = <cfoutput>"#encodeForJavaScript(aboutOwnerTitle)#"</cfoutput>;
			} else if (Id == 3){
				var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('pods.download'))#"</cfoutput>;
			}

			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			$(document.body).append('<div id="aboutWindow"></div>');
			$('#aboutWindow').kendoWindow({
				title: windowTitle,
				// The search window can't be set to full screen per design.
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				resizable: true,
				draggable: true,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: <cfif session.isMobile>getContentWidthPercent()<cfelse>(getContentWidthPercentAsInt()-5 + '%')</cfif>,
				height: '85%',// We must leave room if the user wants to select a bunch of categories.
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/about.cfm?aboutWhat=" + Id,// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					$('#aboutWindow').kendoWindow('destroy');
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.
						  
		}//..function createAboutWindow(Id) {

		// The mobile app has a dedicated button to close the window as the x at the top of the window is small and hard to see 
		function closeAboutWindow(){
			$("#aboutWindow").kendoWindow();
			var aboutWindow = $("#aboutWindow").data("kendoWindow");
			setTimeout(function() {
			  aboutWindow.destroy();
			}, 500);
		}
		
		// Search window -----------------------------------------------------------------------------------------------
		// Search window script
		function createSearchWindow() {

			// Remove the window if it already exists
			if ($("#searchWindow").length > 0) {
				$("#searchWindow").parent().remove();
			}

			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			$(document.body).append('<div id="searchWindow"></div>');
			$('#searchWindow').kendoWindow({

				title: <cfoutput>"#encodeForJavaScript(application.blog.t('menu.search'))#"</cfoutput>,
				// The search window can't be set to full screen per design.
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				resizable: true,
				draggable: true,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: <cfif session.isMobile>getContentWidthPercent()<cfelse>(getContentWidthPercentAsInt()-5 + '%')</cfif>,
				height: '315px',// We must leave room if the user wants to select a bunch of categories.
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/search.cfm",// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					$('#searchWindow').kendoWindow('destroy');
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.
						  
		}//..function searchWindow(Id) {

		// The mobile app has a dedicated button to close the window as the x at the top of the window is small and hard to see 
		function closeSearchWindow(){
			$("#searchWindow").kendoWindow();
			var searchWindow = $("#searchWindow").data("kendoWindow");
			setTimeout(function() {
			  searchWindow.destroy();
			}, 500);
		}

		// Search Results Window. This will be placed underneath the search window.  -----------------------------------
		// Search results script
		function createSearchResultWindow(searchTerm, category, startRow) {

			// Remove the window if it already exists
			if ($("#searchResultsWindow").length > 0) {
				$("#searchResultsWindow").parent().remove();
			}

			$(document.body).append('<div id="searchResultsWindow"></div>');
			$('#searchResultsWindow').kendoWindow({
				title: <cfoutput>"#encodeForJavaScript(application.blog.t('search.results'))#"</cfoutput>,
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				resizable: true,
				draggable: true,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.

				width: <cfif session.isMobile>getContentWidthPercent()<cfelse>(getContentWidthPercentAsInt()-5 + '%')</cfif>,
				height: "85%",
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/searchResults.cfm?searchTerm=" + searchTerm + "&category=" + category,// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					closeSearchResultsWindow();
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.
		}

		// Script to close the window using a button at the end of the page.
		function closeSearchResultsWindow(){
			try {
				$("#searchResultsWindow").kendoWindow();
				var searchResultsWindow = $("#searchResultsWindow").data("kendoWindow");
				searchResultsWindow.close();
			} catch(e) {
				error = 'window no longer initialized';
			}
		}
		
		// Notes: https://fellowtuts.com/jquery/get-query-string-values-url-parameters-javascript/
		function getUrlParameter(name) {
			name = name.replace(/[\[]/, "\\[").replace(/[\]]/, "\\]");
			var regex = new RegExp("[\\?&]" + name + "=([^&#]*)"),
			results = regex.exec(location.search);
			return results === null ? "" : decodeURIComponent(results[1].replace(/\+/g, " "));
		}
		
<cfif arrayLen(getCustomWindows)>		
		// Custom windows --------------------------------------------------------------------------
		
		// Custom window listeners
		// Get the param
		customWindow = getUrlParameter('customWindow');
	<cfloop from="1" to="#arrayLen(getCustomWindows)#" index="i">
		<cfsilent>
		<cfscript>
			try {
				customWindowId = getCustomWindows[i]['CustomWindowContentId'];
				customWindowName = getCustomWindows[i]['WindowName'];
				postId = getCustomWindows[i]['PostRef'];
			} catch (any cfcatch) {
			}
		</cfscript>
		</cfsilent>
		<cfif i eq 1>// Is the customWindow URL parameter present and does it match a known window name?</cfif>
		if (customWindow.length && customWindow == '<cfoutput>#customWindowName#</cfoutput>'){
			// Open the custom window
			createCustomInterfaceWindow(<cfoutput>#customWindowId#,#postId#</cfoutput>);
		}
	</cfloop>
		// Custom window logic to open the custom window
		function createCustomInterfaceWindow(Id, optArgs, otherArgs, otherArgs1) {
			/* Note: the Id is the windowId, optArgs generally is the postId. These arguments were meant to be generic. */
			// Initialize non required args
			otherArgs1 = typeof otherArgs1 !== 'undefined' ? otherArgs1 : '';
	<cfloop from="1" to="#arrayLen(getCustomWindows)#" index="i">
	<cfoutput>
		<cfif i eq 1>
			if (Id == #i#){
				var postId = "#getCustomWindows[i]['PostRef']#";
				var windowName = "#getCustomWindows[i]['WindowName']#";
				var windowTitle = "#getCustomWindows[i]['WindowTitle']#";
				var windowHeight = "#getCustomWindows[i]['WindowHeight']#";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>#getCustomWindows[i]['WindowWidth']#</cfif>";
		<cfelse>
			} else if (Id == #i#){
				var postId = "#getCustomWindows[i]['PostRef']#";
				var windowName = "#getCustomWindows[i]['WindowName']#";
				var windowTitle = "#getCustomWindows[i]['WindowTitle']#";
				var windowHeight = "#getCustomWindows[i]['WindowHeight']#";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>#getCustomWindows[i]['WindowWidth']#</cfif>";
		</cfif>
			<cfif i eq arrayLen(getCustomWindows)>
			}
			</cfif>
	</cfoutput>
	</cfloop>
			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			$(document.body).append('<div id="' + windowName + '"></div>');
			$("#" + windowName).kendoWindow({
				title: windowTitle,
				// The search window can't be set to full screen per design.
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				iframe: false,
				resizable: <cfif session.isMobile>false<cfelse>true</cfif>,
				draggable: <cfif session.isMobile>false<cfelse>true</cfif>,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: windowWidth,
				height: windowHeight,// We must leave room if the user wants to select a bunch of categories.
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/customInterface.cfm?interfaceId=" + Id + "&optArgs=" + optArgs + "&otherArgs=" + otherArgs + "&otherArgs1=" + otherArgs1,// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					// Put this in a try block. There may be duplicate windows which causes the following line to fail
					try {
						$("#" + windowName).kendoWindow('destroy');
					} catch(e){
						// destroy everything within the body. This should only close the kendo window
						kendo.destroy(document.body);
						/*  Other methods to potentially close a Kendo window (these don't work here):
						var thisWindow = $( this ).closest(".k-window-content").data("kendoWindow");
						$("#" +thisWindow).kendoWindow('destroy');
					*/
					}
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.
						  
		}//..function createCustomInterfaceWindow(Id, optArgs, otherArgs, otherArgs1) {
</cfif><!---<cfif arrayLen(getCustomWindows)>--->
	
	<cfif pageTypeId eq 2>

		// Standalone Uppy cropping uploader factory --------------------------------------------------------------
		// Shared by all three "Insert/Edit Image > Upload" bridge windows (74 enclosure, 75 video cover, 76 generic
		// theme/profile) - see includes/templates/js/tinyMce.cfm's OpenWindow listener and each window's own .cfm
		// (enclosureUppyUploadWindow.cfm, videoCoverUppyUploadWindow.cfm, imageUploadUppyUploadWindow.cfm), which
		// now just compute their own few different values and call this. config:
		//   containerId          - id of the empty <div> the Dashboard renders into (required)
		//   endpoint             - the uploadImage() URL, already carrying whichever mediaProcessType/entityId
		//                          query params that screen needs (required)
		//   windowSelector       - id of the Kendo Window to destroy once the upload completes (required)
		//   onComplete           - called after the window closes, eg. onPostEnclosureSubmit() (required)
		//   qualitySliderSelector - jQuery selector for a Kendo Slider widget to read a per-upload quality value
		//                          from (optional - every upload window has one since 11-05, uploadQualitySlider.cfm)
		//   qualityEstimateSelector - where to say about how big the picked picture will be at that quality (optional)
		function createStandaloneUppyUploadWindow(config) {
			var uppyInstance = Uppy.Core({
				restrictions: {
					maxNumberOfFiles: 1,
					allowedFileTypes: <cfif application.imageEngineSupportsWebP>['image/*']<cfelse>['.jpg', '.jpeg', '.png', '.gif', '.bmp'].concat(galaxiePictures.wants(config.endpoint) ? ['.webp'] : [])</cfif><!--- Where this server can't read WebP, the browser makes it a JPG first (galaxiePictures.js), for a post's pictures only --->
				}
			})

			.use(Uppy.Dashboard, {
				theme: '<cfoutput>#(darkTheme ? "dark" : "light")#</cfoutput>',
				inline: true,
				target: '#' + config.containerId,
				height: 350,
				proudlyDisplayPoweredByUppy: false
			})

			.use(Uppy.Webcam, { target: Uppy.Dashboard })

			.use(Uppy.ImageEditor, {
				target: Uppy.Dashboard,
				quality: 0.8
			})

			.use(Uppy.XHRUpload, {
				fieldName: 'file',
				formData: true,
				bundle: false,
				// This is Uppy 1.x, and uploadImage() is a remote CFC method that rejects the whole request if an
				// unrecognized form field shows up - keep this whitelist in sync with whatever setMeta() calls below.
				metaFields: ['quality', 'webpCopy', 'cardCopy', 'makeWebp'],
				endpoint: config.endpoint
			});

			var uppyResponse = null;
			// Smaller pictures (2026-12-03): made in the browser, just before the upload.
			var uploadQuality = function () {
				var slider = config.qualitySliderSelector ? $(config.qualitySliderSelector).data("kendoSlider") : null;
				return slider ? slider.value() : 0;
			};
			galaxiePictures.useWith(uppyInstance, config.endpoint, uploadQuality);

			<!--- The size estimate (11-05, owner): the picked picture, after any crop, made smaller the same way as for the upload
			(galaxiePictures.js), again as the slider moves. --->
			if (config.qualitySliderSelector && config.qualityEstimateSelector) {
				var estimateFile = null;
				var estimateName = "";
				var estimateTimer = null;
				var estimateRun = 0;
				var estimateSay = function (text) { $(config.qualityEstimateSelector).text(text); };
				var estimateKb = function (bytes) { return Math.max(1, Math.round(bytes / 1024)).toLocaleString() + " KB"; };
				var runEstimate = function () {
					if (!estimateFile) { return; }
					var run = ++estimateRun, file = estimateFile;
					var asIs = function () { if (run === estimateRun) { estimateSay("This picture is " + estimateKb(file.size) + ". It will be saved as it is."); } };
					if (!galaxiePictures.wants(config.endpoint)) { asIs(); return; }
					galaxiePictures.prepare(file, { quality: uploadQuality(), name: estimateName, webp: galaxiePictures.copies(config.endpoint) }).then(function (made) {
						if (run !== estimateRun) { return; }
						if (made.makeWebp) { estimateSay("This picture is " + estimateKb(file.size) + ". Your blog will make a smaller copy for your readers."); return; }
						var small = made.webp || made.file;
						if (small === file) { asIs(); return; }
						estimateSay("This picture is " + estimateKb(file.size) + ". Your readers will get " + estimateKb(small.size) + ".");
					}, function () { if (run === estimateRun) { estimateSay("This picture can't be read."); } });
				};
				var loadEstimate = function (file) {
					if (!file || !file.data) { return; }
					estimateFile = file.data;
					estimateName = file.name;
					estimateSay("Working out the size...");
					runEstimate();
				};
				uppyInstance.on('file-added', loadEstimate);
				<!--- After a crop or rotate in Uppy's image editor, the file is the edited one. --->
				uppyInstance.on('file-editor:complete', loadEstimate);
				uppyInstance.on('file-removed', function () {
					estimateFile = null; estimateRun++;
					estimateSay("Pick a picture to see about how big it will be.");
				});
				var estimateSlider = $(config.qualitySliderSelector).data("kendoSlider");
				if (estimateSlider) {
					var estimateSoon = function () { clearTimeout(estimateTimer); estimateTimer = setTimeout(runEstimate, 150); };
					estimateSlider.bind("slide", estimateSoon);
					estimateSlider.bind("change", estimateSoon);
				}
			}

			uppyInstance.on('upload', function(data) {
				if (config.qualitySliderSelector) {
					var qualitySliderWidget = $(config.qualitySliderSelector).data("kendoSlider");
					if (qualitySliderWidget) {
						uppyInstance.setMeta({ quality: qualitySliderWidget.value() });
					}
				}
				$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while the image is uploaded.", icon: "k-ext-information" }));
			});

			uppyInstance.on('upload-success', function(file, response) {
				// Hide here, not just in 'complete' below - 'complete' doesn't reliably fire for every screen this
				// is used on (see [[enclosure-insert-image-upload-tab-uppy-bridge]]), so this is the reliable spot.
				setTimeout(function() { kendo.ui.ExtWaitDialog.hide(); }, 500);
				if (response.body.errorMessage) {
					uppyResponse = null;
					alert("Error: " + response.body.errorMessage);
				} else {
					uppyResponse = response.body;
				}
			});

			uppyInstance.on('upload-error', function(file, error, response) {
				setTimeout(function() { kendo.ui.ExtWaitDialog.hide(); }, 500);
				$.when(kendo.ui.ExtYesNoDialog.show({
					title: "Upload failed",
					message: "The following error was encountered: " + error + ". Do you want to retry the upload?",
					icon: "k-ext-warning",
					width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
					height: "215px"
				})).done(function(response) {
					if (response['button'] == 'Yes') {
						uppyInstance.retryUpload(file.id);
					}
				});
			});

			<!--- Edit picture (11-05): the picture galaxieEditPicture asked for, put in and opened in the editor. --->
			var pendingEdit = window.galaxiePendingEditPicture;
			if (pendingEdit && pendingEdit.windowSelector === config.windowSelector) {
				window.galaxiePendingEditPicture = null;
				try {
					var editId = uppyInstance.addFile({ name: pendingEdit.name, type: pendingEdit.blob.type, data: pendingEdit.blob, source: 'Local', isRemote: false });
					setTimeout(function () {
						try { uppyInstance.getPlugin('Dashboard').openFileEditor(uppyInstance.getFile(editId)); } catch (e) {}
					}, 300);
				} catch (e) {}
			}

			uppyInstance.on('complete', function(result) {
				setTimeout(function() { kendo.ui.ExtWaitDialog.hide(); }, 500);

				if (!uppyResponse) { return; }
				try { window.galaxieRemoveDeadEditors(); } catch (e) {}

				// Insert into whichever TinyMCE editor is currently active - the existing NodeChange listener in
				// tinyMce.cfm takes it from here (clears any prior enclosure image/video, saves the new URL),
				// exactly as it already does for TinyMCE's own native upload path. Has to happen before the
				// dialog/window closes below, while tinymce.activeEditor still points at this editor.
				if (typeof tinymce !== 'undefined' && tinymce.activeEditor) {
					<!--- The Hero and Cover windows show one picture: the upload replaces the preview (it was saved on the server by the
					upload; their editors don't save what appears in them any more, 2026-11-06). --->
					<!--- The editor ids carry a number (enclosureEditor3337). --->
					var uploadEditorId = tinymce.activeEditor.id || '';
					if (uploadEditorId.indexOf('enclosureEditor') === 0 || uploadEditorId.indexOf('heroCoverImageEditor') === 0) {
						tinymce.activeEditor.setContent('<img src="' + uppyResponse.location + '" alt="">');
						$("#externalImageUrl").val(uppyResponse.location);
						if (uploadEditorId.indexOf('enclosureEditor') === 0 && typeof window.galaxieRefreshHeroEditorPreview === 'function') { window.galaxieRefreshHeroEditorPreview(); }
					} else {
						tinymce.activeEditor.insertContent('<img src="' + uppyResponse.location + '" alt="">');
					}
					try { tinymce.activeEditor.windowManager.close(); } catch(e) {}
				}

				uppyInstance.cancelAll();
				uppyResponse = null;

				// Called last since destroying the window tears down the page this script is running in.
				try { $("#" + config.windowSelector).kendoWindow('destroy'); } catch(e) {}
				try { config.onComplete(); } catch(e) {}
			});

			return uppyInstance;
		}//..function createStandaloneUppyUploadWindow(config) {

		// Administrative Interface window --------------------------------------------------------------------------
		<!--- Features that need setting up first (2026-10-20, owner): instead of opening a window that can't work (eg. a map with no
		Azure Maps key), say what's missing and offer to open Blog Options at the right section. galaxieSetupMissing is worked out
		on the server; each feature's window ids are listed in galaxieNeedsSetupFor inside createAdminInterfaceWindow. --->
		var galaxieSetupMissing = {
			maps: <cfoutput>#(isDefined("application.azureMapsApiKey") and len(trim(application.azureMapsApiKey))) ? "false" : "true"#</cfoutput>,
			gsap: <cfoutput>#(isDefined("application.includeGsap") and isBoolean(application.includeGsap) and application.includeGsap) ? "false" : "true"#</cfoutput>
		};
		function galaxieShowNeedsSetup(feature) {
			var info = {
				maps: {
					title: "Maps need an Azure Maps key",
					message: "Maps and map routes are drawn by Azure Maps, which needs a free Azure Maps account and its key. Add the key in Blog Options, under Azure Maps Library, then come back here. <a href=\"https://galaxieblog.org/maps-in-posts\" target=\"_blank\" rel=\"noopener\">How to get a key</a>",
					section: "azuremapslibrary"
				},
				gsap: {
					title: "Scenes need GreenSock",
					message: "Scenes move with GreenSock (GSAP), a free animation library, which is switched off on this blog. Switch it on in Blog Options, under Greensock Animation Library, then come back here. While it is off, scenes already on posts show without movement.",
					section: "greensockanimationlibrary"
				}
			}[feature];
			if (!info) { return; }
			$.when(kendo.ui.ExtYesNoDialog.show({ title: info.title, message: info.message + "<br><br>Open Blog Options now?", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function (answer) {
				if (answer && answer.button === "Yes") { createAdminInterfaceWindow(38, info.section); }
			});
		}

		<!--- Text editors left behind by closed windows (11-06): a window's destroy doesn't remove its TinyMCE editor, so the editor lived
		on with no page under it, and code that asked for "the Hero window's editor" or tinymce.activeEditor got the dead one and failed
		(the Cover window didn't close on the first Submit). Removed when a window opens and before an upload hands its picture back. --->
		window.galaxieRemoveDeadEditors = function () {
			if (!window.tinymce || !tinymce.editors) { return; }
			$.each(tinymce.editors.slice(), function (i, ed) {
				var box = null;
				try { box = ed.getContainer(); } catch (e) {}
				if (!box || !document.body.contains(box)) { try { ed.remove(); } catch (e) { try { tinymce.remove(ed); } catch (e2) {} } }
			});
		};

		<!--- And as soon as any window is destroyed (2026-11-08, owner): an editor closed with the cursor in a table left its floating table
		toolbar on the page until the next window opened. Only editors whose window is gone are removed, so an editor still on the page is safe. --->
		window.galaxieWatchWindowDestroy = function () {
			if (!window.kendo || !kendo.ui || !kendo.ui.Window || kendo.ui.Window.fn.galaxieWatchesDestroy) { return; }
			var originalDestroy = kendo.ui.Window.fn.destroy;
			kendo.ui.Window.fn.destroy = function () {
				var result = originalDestroy.apply(this, arguments);
				setTimeout(function () { try { window.galaxieRemoveDeadEditors(); } catch (e) {} }, 0);
				return result;
			};
			kendo.ui.Window.fn.galaxieWatchesDestroy = true;
		};

		function createAdminInterfaceWindow(Id, optArgs, otherArgs, otherArgs1) {
			try { window.galaxieWatchWindowDestroy(); } catch (e) {}
			try { window.galaxieRemoveDeadEditors(); } catch (e) {}
			/* Note: the Id is the window, optArgs generally is the post or comment id, otherArgs typically is the name of the tinymce widget, and otherArgs 1 is generally the id of the widget in the database (ie. the mapId). The arguments were meant to be generic. */
			
			// Initialize non required args
			otherArgs1 = typeof otherArgs1 !== 'undefined' ? otherArgs1 : '';
			// Features that need setting up first (see galaxieShowNeedsSetup above): window id -> feature.
			var galaxieNeedsSetupFor = { 19: "maps", 20: "maps", 21: "maps", 106: "gsap", 107: "gsap", 108: "gsap" };
			if (galaxieNeedsSetupFor[Id] && galaxieSetupMissing[galaxieNeedsSetupFor[Id]]) { galaxieShowNeedsSetup(galaxieNeedsSetupFor[Id]); return; }
			
			// Set the window name, title, height and width
			if (Id == 0){
				var windowName = "loginWindow";
				var windowTitle = "Log In";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
			} else if (Id == 1){
				var windowName = "recentCommentsGridWindow";
				var windowTitle = "Blog Comments";
				var windowHeight = "<cfif session.isMobile>85%<cfelse>75%</cfif>%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
			} else if (Id == 2){
				var windowName = "commentDetailWindow";
				var windowTitle = "Edit Comment";
				var windowHeight = "66%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
			} else if (Id == 3){
				/* This window is shared by the gallery and carousel */
				var windowName = "galleryWindow";
				if (otherArgs == "gallery"){
					var windowTitle = "Create Gallery";
				} else {
					var windowTitle = "Create Carousel";
				}
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>732px</cfif>";
			} else if (Id == 4){
				var windowName = "galleryItemsWindow";
				var windowTitle = "Gallery Items";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
			} else if (Id == 5){
				var windowName = "PostsWindow";
				var windowTitle = "Blog Posts";
				var windowHeight = "<cfif session.isMobile>80%<cfelse>75%</cfif>%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
			} else if (Id == 6){
				var windowName = "postDetailWindow";
				var windowTitle = "Edit Post";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>90%</cfif>";<!--- 90%: the whole editor toolbar fits (owner, 10-16) --->
			} else if (Id == 7){
				var windowName = "userDetailWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				// This window handles user and profile updates as well as adding new users. If the otherArgs is 'addUser', we will insert data. Otherwise, the optArgs should be the numeric User.UserId.
				if (otherArgs == 'addUser'){
					var windowTitle = "Add User";
				// No user id (createAdminInterfaceWindow(7), the User Profile icon and links): it's the person's own profile (owner 11-16).
				} else if (otherArgs == 'editProfile' || optArgs === undefined || optArgs === null || optArgs === '' || isNaN(optArgs)){
					var windowTitle = "User Profile";
				} else {
				 	var windowTitle = "Edit User";
				}
			} else if (Id == 8){
				var windowName = "roleNameWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
				var windowTitle = "Add New Role";
			} else if (Id == 9){
				var windowName = "confirmPasswordWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
				var windowTitle = "Confirm Password";
			} else if (Id == 10){
				var windowName = "userLoginHistoryWindow";
				var windowHeight = "66%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Log-in History";
			} else if (Id == 11){
				var windowName = "userProfileWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Edit Profile";
			} else if (Id == 12){
				var windowName = "addCategoryWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
				var windowTitle = "Add Category";
			} else if (Id == 13){
				var windowName = "postEnclosureWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Hero";
			} else if (Id == 14){
				var windowName = "postEnclosureVideoWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>732px</cfif>";
				var windowTitle = "Post Video";
			} else if (Id == 15){
				var windowName = "jsonLdWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Post JSON-LD (Prettified)";
			} else if (Id == 16){
				var windowName = "webVttFileWindow";
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "WebVTT File";
			} else if (Id == 17){
				var windowName = "uploadWebVttFileWindow";
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>732px</cfif>";
				var windowTitle = "Upload WebVTT File";
			} else if (Id == 18){
				var windowName = "videoCoverWindow";
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Video Cover";
			} else if (Id == 19){
				var windowName = "mapWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>860px</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>1180px</cfif>";
				var windowTitle = "Map";
			} else if (Id == 20){
				var windowName = "mapRoutingWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>860px</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>1180px</cfif>";
				var windowTitle = "Map Routes";
			} else if (Id == 21){
				var windowName = "cursorImageWindow";
				var windowHeight = "75%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
				var windowTitle = "Create Map Cursor";
			} else if (Id == 22){
				var windowName = "cleanedJsonLdWindow";
				var windowHeight = "75%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
				var windowTitle = "Actual JSON LD";
			} else if (Id == 23){ 
				var windowName = "postAliasWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
				var windowTitle = "Edit Alias"; 
			} else if (Id == 24){
				var windowName = "newPostWindow";
				<!--- Best first guess from optArgs so the title doesn't flash "Create Post" before the window's own script runs; newPost.cfm keeps this in sync afterward as the Post Type radio changes. --->
				if (optArgs == 'newPage') {
					var windowTitle = "Create Page";
				} else if (optArgs == 'newPageCollection') {
					var windowTitle = "Create Page Collection";
				} else {
					var windowTitle = "Create Post";
				}
				var windowHeight = "<cfif session.isMobile>66%<cfelse>66%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
			} else if (Id == 25){
				var windowName = "categoryGridWindow";
				var windowTitle = "Categories";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "<cfif session.isMobile>85%<cfelse>75%</cfif>%";
			} else if (Id == 26){
				var windowName = "subscriberGridWindow";
				var windowTitle = "Subscribers";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "75%";
			} else if (Id == 27){
				var windowName = "addSubscriberWindow";
				var windowTitle = "Add Subscriber";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>40%</cfif>";
				var windowHeight = "40%";
			} else if (Id == 28){
				var windowName = "userGridWindow";
				var windowTitle = "Users";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "75%";
			} else if (Id == 29){
				var windowName = "themeGridWindow";
				var windowTitle = "Themes";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "75%";
			} else if (Id == 30){
				var windowName = "themeSettingsWindow";
				var windowTitle = "Theme Settings";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "85%";
			} else if (Id == 31){
				var windowName = "uploadFontWindow";
				var windowTitle = "Upload Font";
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>732px</cfif>";
			} else if (Id == 32){
				var windowName = "uploadFontDetailsWindow";
				var windowTitle = "Font Details";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "85%";
			} else if (Id == 33){
				var windowName = "fontGridWindow";
				var windowTitle = "Fonts";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "<cfif session.isMobile>85%<cfelse>75%</cfif>";
			} else if (Id == 34){
				var windowName = "fontDetailWindow";
				var windowTitle = "Font Detail";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "60%";
			} else if (Id == 35){
				var windowName = "genericImageUploadWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>732px</cfif>";
				var windowTitle = "Upload Image";
			} else if (Id == 36){
				var windowName = "favIconUploadWindow";
				var windowHeight = "85%";
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>732px</cfif>";
			} else if (Id == 37){
				var windowName = "newThemeWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Create New Theme";
			} else if (Id == 38){
				var windowName = "optionsWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Blog Options";
			} else if (Id == 39){
				var windowName = "settingsWindow";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Blog Settings";
			} else if (Id == 40){
				var windowName = "updatesWindow";
				var windowHeight = "65%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Checking for Blog Updates";
			} else if (Id == 41){
				// Import and Export (2026-11-17, owner): backups and Galaxie Blog packages. See admin/adminInterface/importExport.cfm.
				var windowName = "dataImportWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Backup, Import and Export";
			} else if (Id == 134){
				// Plugins (2026-11-23, owner): see admin/adminInterface/plugins.cfm.
				var windowName = "pluginsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Plugins";
			} else if (Id == 137){
				// Files (2026-12-16, owner): the file manager. See admin/adminInterface/fileManager.cfm.
				var windowName = "fileManagerWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>88%</cfif>";
				var windowTitle = "File Manager";
			} else if (Id == 160){
				// Languages (5.35): the languages the blog offers its readers. See admin/adminInterface/languages.cfm.
				var windowName = "languagesWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>70%</cfif>";
				var windowTitle = "Languages";
			} else if (Id == 139){
				// Documents (2026-12-17, owner): see admin/adminInterface/documents.cfm.
				var windowName = "documentsWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>88%</cfif>";
				var windowTitle = "Documents";
			} else if (Id == 140){
				// Insert Documents (2026-12-17), from the post editor's Insert Documents button - see admin/adminInterface/insertDocuments.cfm.
				var windowName = "insertDocumentsWindow";
				var windowHeight = "<cfif session.isMobile>50%<cfelse>35%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>40%</cfif>";
				var windowTitle = "Insert Documents";
			} else if (Id == 151){
				// Sites (2026-12-22, multi-site management): every Galaxie site on one screen. See admin/adminInterface/sites.cfm.
				var windowName = "sitesWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>85%</cfif>";
				var windowTitle = "Sites";
			} else if (Id == 141){
				// Approve an update (2026-12-19, owner): the release updater waits for an answer here. See admin/adminInterface/releaseApproval.cfm.
				var windowName = "releaseApprovalWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Approve an update";
			} else if (Id == 136){
				// Roles (2026-12-10, owner): see admin/adminInterface/roles.cfm.
				var windowName = "rolesWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Roles";
			} else if (Id == 135){
				// A plugin's own settings page (2026-11-23): optArgs = its folder name, otherArgs = its title.
				var windowName = "pluginSettingsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = otherArgs ? otherArgs : "Plugin settings";
			} else if (Id == 133){
				// Integrations (2026-11-22, owner): outgoing webhooks. See admin/adminInterface/integrations.cfm.
				var windowName = "integrationsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				// Wider (2026-12-13, owner: "make the buttons wider so they don't wrap. If you need to, make the window wider").
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Integrations";
			} else if (Id == 132){
				// Member Groups (2026-11-19, owner, members-only step 3): admin/adminInterface/memberGroups.cfm.
				var windowName = "memberGroupsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Member Groups";
			} else if (Id == 131){
				// Deleted posts and pages (2026-11-18, owner): admin/adminInterface/deletedPosts.cfm.
				var windowName = "deletedPostsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Deleted posts and pages";
			} else if (Id == 130){
				// Revision history of a post or page (2026-11-18, owner): admin/adminInterface/postRevisions.cfm. optArgs = postId.
				var windowName = "postRevisionsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>80%</cfif>";
				var windowTitle = "Revision history";
			} else if (Id == 129){
				// The older BlogCFC import (WDDX files), until BlogCFC is in Import and Export.
				var windowName = "blogCfcImportWindow";
				var windowHeight = "65%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "BlogCFC Import (older)";
			} else if (Id == 42){
				var windowName = "postHeaderWindow";
				var windowHeight = "65%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Post Header";
			} else if (Id == 43){
				var windowName = "blogSortDateWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Change Post Sort Date";
			} else if (Id == 44){
				var windowName = "setPostThemeWindow";
				var windowHeight = "45%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Set Post Theme";
			} else if (Id == 45){
				var windowName = "customWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Create Custom Window";
			} else if (Id == 46){
				var windowName = "postCssWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Post CSS";
			} else if (Id == 47){
				var windowName = "postJavaScriptWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Post JavaScript";
			} else if (Id == 48){
				var windowName = "visitorLogWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
				var windowTitle = "Visitor Logs";
			} else if (Id == 49){
				var windowName = "addTagWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
				var windowTitle = "Add Tag";
			} else if (Id == 50){
				var windowName = "tagGridWindow";
				var windowTitle = "Tags";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowHeight = "<cfif session.isMobile>85%<cfelse>75%</cfif>%";
			} else if (Id == 51){
				var windowName = "carouselItemsWindow";
				var windowTitle = "Carousel Images";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
			} else if (Id == 52){
				var windowName = "codeMirrorEditor";
				var windowTitle = "Code Editor";
				var windowHeight = "66%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
			} else if (Id == 53){
				var windowName = "contentTemplateEditor";
				var windowTitle = "Content Template Editor";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
			} else if (Id == 54){
				var windowName = "contentTemplateEditor";
				var windowTitle = "Content Editor";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
			} else if (Id == 55){
				var windowName = "contentTemplates";
				var windowTitle = "Content Template Properties";
				var windowHeight = "85%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
			} else if (Id == 56){
				var windowName = "postUrlRedirectWindow";
				var windowHeight = "40%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
				var windowTitle = "Post URL Redirect";
			} else if (Id == 57){
				var windowName = "PageWindow";
				var windowTitle = "Pages";
				var windowHeight = "<cfif session.isMobile>80%<cfelse>75%</cfif>%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
			} else if (Id == 58){
				var windowName = "adminLogWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Administrative Logs";
			} else if (Id == 59){
				var windowName = "errorLogWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Error Log";
			} else if (Id == 60){
				var windowName = "errorDetailWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Error Detail";
			} else if (Id == 61){
				var windowName = "searchQueryWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Search Queries";
			} else if (Id == 62){
				var windowName = "reactionLogWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Reaction Log";
			} else if (Id == 63){
				var windowName = "anonymousUserWindow";
				var windowHeight = "50%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Visitor Details";
			} else if (Id == 64){
				var windowName = "userVisitsWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "User Visits";
			} else if (Id == 65){
				var windowName = "userRatingWindow";
				var windowHeight = "66%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "User Visits";
			} else if (Id == 66){
				var windowName = "banVisitorsWindow";
				var windowHeight = "60%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Ban Visitors";
			} else if (Id == 67){
				var windowName = "bannedUsersGridWindow";
				var windowHeight = "70%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
				var windowTitle = "Banned Users";
			} else if (Id == 69){
				var windowName = "scheduleReleaseWindow";
				var windowHeight = "45%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Schedule Release";
			} else if (Id == 68){
				var windowName = "configurePageCollectionsWindow";
				var windowHeight = "<cfif session.isMobile>80%<cfelse>75%</cfif>%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
				var windowTitle = "Page Collections";
			} else if (Id == 70){
				var windowName = "configureHomepageWindow";
				var windowHeight = "75%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Configure Homepage";
			} else if (Id == 82){
				// Configure Menu (2026-10-10, 4.8) - see admin/adminInterface/configureMenu.cfm.
				var windowName = "configureMenuWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Configure Menu";
			} else if (Id == 83){
				// Forms (2026-10-13) - see admin/adminInterface/webForms.cfm.
				var windowName = "webFormsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Forms";
			} else if (Id == 84){
				// Form editor (2026-10-13) - optArgs is the webFormId, 0 for a new form. See admin/adminInterface/webFormDetail.cfm.
				var windowName = "webFormDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>65%</cfif>";
				var windowTitle = "Form";
			} else if (Id == 85){
				// A form's submissions (2026-10-13) - optArgs is the webFormId. See admin/adminInterface/webFormSubmissions.cfm.
				var windowName = "webFormSubmissionsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Form Submissions";
			} else if (Id == 86){
				// Insert Form (2026-10-13), from the post editor's Insert Form button - see admin/adminInterface/insertWebForm.cfm.
				var windowName = "insertWebFormWindow";
				var windowHeight = "<cfif session.isMobile>50%<cfelse>30%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>40%</cfif>";
				var windowTitle = "Insert Form";
			} else if (Id == 87){
				// Bookings (2026-10-14), from the admin icon - see admin/adminInterface/bookings.cfm.
				var windowName = "bookingsWindow";
				var windowHeight = "<cfif session.isMobile>75%<cfelse>50%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Bookings";
			} else if (Id == 88){
				// Locations for bookings (2026-10-14) - see admin/adminInterface/locations.cfm.
				var windowName = "locationsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Locations";
			} else if (Id == 89){
				// The location editor (2026-10-14) - see admin/adminInterface/locationDetail.cfm.
				var windowName = "locationDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Location";
			} else if (Id == 90){
				// Booking types (2026-10-14) - see admin/adminInterface/bookingTypes.cfm.
				var windowName = "bookingTypesWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Booking types";
			} else if (Id == 91){
				// The booking type editor (2026-10-14) - see admin/adminInterface/bookingTypeDetail.cfm.
				var windowName = "bookingTypeDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Booking type";
			} else if (Id == 92){
				// Hours and days off for bookings (2026-10-14) - see admin/adminInterface/bookingHours.cfm.
				var windowName = "bookingHoursWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Hours";
			} else if (Id == 93){
				// Insert Booking (2026-10-14), from the post editor's Insert Booking button - see admin/adminInterface/insertBooking.cfm.
				var windowName = "insertBookingWindow";
				var windowHeight = "<cfif session.isMobile>50%<cfelse>35%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>40%</cfif>";
				var windowTitle = "Insert Booking";
			} else if (Id == 94){
				// The bookings list (2026-10-14) - see admin/adminInterface/bookingsList.cfm.
				var windowName = "bookingsListWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>80%</cfif>";
				var windowTitle = "Bookings";
			} else if (Id == 95){
				// One booking (2026-10-14) - see admin/adminInterface/bookingDetail.cfm.
				var windowName = "bookingDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Booking";
			} else if (Id == 96){
				// The bookings calendar (2026-10-15) - see admin/adminInterface/bookingsCalendar.cfm.
				var windowName = "bookingsCalendarWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
				var windowTitle = "Bookings calendar";
			} else if (Id == 97){
				// Member accounts (2026-10-15) - see admin/adminInterface/members.cfm.
				var windowName = "membersWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Members";
			} else if (Id == 98){
				// One member (2026-10-15) - see admin/adminInterface/memberDetail.cfm.
				var windowName = "memberDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>65%</cfif>";
				var windowTitle = "Member";
			} else if (Id == 99){
				// An event on a post (2026-10-15) - see admin/adminInterface/eventDetail.cfm.
				var windowName = "eventDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Event";
			} else if (Id == 100){
				// An event's sign-ups (2026-10-15) - see admin/adminInterface/eventRsvps.cfm.
				var windowName = "eventRsvpsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Event sign-ups";
			} else if (Id == 101){
				// Every event (2026-10-15) - see admin/adminInterface/events.cfm.
				var windowName = "eventsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Events";
			// 102 is retired (2026-10-17): it was the People window, replaced by Members (97). Don't reuse the number.
			} else if (Id == 103){
				// A person's profile on the site (2026-10-16; part of Members 2026-10-17) - optArgs is the PersonCardId, 0 for a new
				// one (otherArgs = name, otherArgs1 = email to start with). See admin/adminInterface/personDetail.cfm.
				var windowName = "personDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Profile on the site";
			} else if (Id == 104){
				// A booking page (2026-10-17): what it offers - optArgs is the page's PostId. See admin/adminInterface/bookingPageDetail.cfm.
				var windowName = "bookingPageWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>55%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Booking page";
			} else if (Id == 105){
				// Member sign-ins (2026-10-17): every time a member signed in, like the admin log - optArgs is the MemberId, or 0 for
				// everyone. See admin/adminInterface/memberSignIns.cfm.
				var windowName = "memberSignInsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Member sign-ins";
			} else if (Id == 106){
				// Scenes (2026-10-19, Galaxie 5): every scene - see admin/adminInterface/scenes.cfm.
				var windowName = "scenesWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>65%</cfif>";
				var windowTitle = "Scenes";
			} else if (Id == 107){
				// Scene editor (2026-10-19, Galaxie 5) - optArgs is the SceneId, 0 for a new scene. Side by side with a live preview,
				// so it is nearly full screen. See admin/adminInterface/sceneDetail.cfm.
				var windowName = "sceneDetailWindow";
				var windowHeight = "92%";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>96%</cfif>";
				var windowTitle = "Scene";
			} else if (Id == 108){
				// A post's scene (2026-10-19, Galaxie 5), from the Scene button in the post editor - optArgs is the PostId.
				// See admin/adminInterface/postScene.cfm.
				var windowName = "postSceneWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>65%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>70%</cfif>";
				var windowTitle = "Scene for this post";
			} else if (Id == 109){
				// A post's hero text (2026-10-19, Galaxie 5), from the Hero text button in the post editor - optArgs is the PostId.
				// See admin/adminInterface/postHeroText.cfm.
				var windowName = "postHeroTextWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				<!--- 11-04 (owner): 45% of the screen; the old 60% stretched the fields and the preview. --->
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Hero text";
			} else if (Id == 110){
				// Themes (2026-10-20, Galaxie 5): the theme in use, a theme's look beside a live preview of the site, the site's
				// pictures, content and custom code. Nearly full screen for the preview. See admin/adminInterface/themeEditor.cfm.
				var windowName = "themeEditorWindow";
				var windowHeight = "92%";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>96%</cfif>";
				var windowTitle = "Themes";
			} else if (Id == 111){
				// The shop (2026-10-21; called Shop since 10-22, owner): 111 the shop - its settings, pages and products, 112 a product (optArgs = ProductId, 0 for a new one),
				// 113 Orders (optArgs = paid, toShip or all), 114 an order (optArgs = ShopOrderId). See models/Shop.cfc.
				var windowName = "productsWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>65%</cfif>";
				var windowTitle = "Shop";
			} else if (Id == 112){
				var windowName = "productDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Product";
			} else if (Id == 113){
				var windowName = "shopOrdersWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Orders";
			} else if (Id == 114){
				var windowName = "shopOrderDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Order";
			} else if (Id == 115){
				// Insert Product (2026-10-21), from the post editor's Insert Product button - see admin/adminInterface/insertProduct.cfm.
				var windowName = "insertProductWindow";
				var windowHeight = "<cfif session.isMobile>50%<cfelse>35%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>40%</cfif>";
				var windowTitle = "Insert Product";
			} else if (Id == 116){
				// A shop page (2026-10-21): what the page offers - see admin/adminInterface/shopPageDetail.cfm. optArgs is the PostId.
				var windowName = "shopPageWindow";
				var windowHeight = "<cfif session.isMobile>80%<cfelse>60%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>45%</cfif>";
				var windowTitle = "Shop page";
			} else if (Id == 117){
				// Traffic Sources (2026-10-25): the sites people came from. optArgs is the days (7, 30, 90 or 0). See includes/grids/*/trafficSources.cfm.
				var windowName = "trafficSourcesWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Traffic Sources";
			} else if (Id == 118){
				// Email Log (2026-10-31): what the blog sent. See includes/grids/*/emailLog.cfm.
				var windowName = "emailLogWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>75%</cfif>";
				var windowTitle = "Email Log";
			} else if (Id == 128){
				// Notification Log (2026-11-16, owner): every notification sent, for debugging. See includes/grids/*/notificationLog.cfm.
				var windowName = "notificationLogWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>80%</cfif>";
				var windowTitle = "Notification Log";
			} else if (Id == 119){
				// Moving hero wizard (11-04, owner: the Hero window's moving hero section was long and confusing): picture, heading,
				// style and an optional cover, one step at a time. optArgs is the postId. See admin/adminInterface/movingHeroWizard.cfm.
				var windowName = "movingHeroWizardWindow";
				<!--- 860px fits the Picture step's cards with no empty space below (owner 11-04); the taller Heading step scrolls. --->
				var windowHeight = "<cfif session.isMobile>92%<cfelse>860px</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>940px</cfif>";
				var windowTitle = "Moving hero";
			} else if (Id == 170){
				// Journey (2026-12-25, owner): a road trip that plays in the hero, with its stops, pictures and options. optArgs is the postId. See
				// admin/adminInterface/journeyEditor.cfm.
				var windowName = "journeyWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>860px</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>1180px</cfif>";
				var windowTitle = "Journey";
			} else if (Id == 127){
				// Sign-in Options (11-13, owner): Google sign-in for members and Windows sign-in; "(Optional)" in the title (owner 11-15). See admin/adminInterface/signInOptions.cfm.
				var windowName = "signInOptionsWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>65%</cfif>";
				var windowTitle = "Sign-in Options (Optional)";
			} else if (Id == 126){
				// Reply to a comment (11-07, owner): see admin/adminInterface/commentReply.cfm. Closes when the reply is sent.
				var windowName = "commentReplyWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>65%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Reply to a comment";
			} else if (Id == 125){
				// Trusted Commenters (11-07, owner): see admin/adminInterface/trustedCommenters.cfm.
				var windowName = "trustedCommentersWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Trusted Commenters";
			} else if (Id == 150){
				// Visitor paths (2026-12-20, owner). See admin/adminInterface/visitorPaths.cfm.
				var windowName = "visitorPathsWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>70%</cfif>";
				var windowTitle = "Visitor paths";
			} else if (Id == 138){
				// Statistics (2026-12-17, owner): charts of visits, reads, sources, posts, countries and engagement. See admin/adminInterface/statistics.cfm.
				var windowName = "statisticsWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>90%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>85%</cfif>";
				var windowTitle = "Statistics";
			} else if (Id == 124){
				// Most read (11-07, owner): every post read this week. See admin/adminInterface/mostRead.cfm.
				var windowName = "mostReadWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>75%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>60%</cfif>";
				var windowTitle = "Most read";
			} else if (Id == 123){
				// Forms wizard (11-07, owner): what it's for, questions, after it's sent, with a preview. See admin/adminInterface/formWizard.cfm.
				var windowName = "formWizardWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>85%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>80%</cfif>";
				var windowTitle = "Forms wizard";
			} else if (Id == 122){
				// Insert Scene (11-07, owner): from the post editor's Insert > Scene. See admin/adminInterface/insertScene.cfm.
				var windowName = "insertSceneWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>80%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>70%</cfif>";
				var windowTitle = "Insert Scene";
			} else if (Id == 121){
				// Scene wizard (11-06, owner): look, words, motion, where it shows, with a live preview. See admin/adminInterface/sceneWizard.cfm.
				var windowName = "sceneWizardWindow";
				var windowHeight = "<cfif session.isMobile>92%<cfelse>90%</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>92%</cfif>";
				var windowTitle = "Scene wizard";
			} else if (Id == 120){
				// A post's hero style (11-04, moved out of the Hero window): the style cards. optArgs is the postId. See
				// admin/adminInterface/postHeroStyle.cfm.
				var windowName = "postHeroStyleWindow";
				var windowHeight = "<cfif session.isMobile>80%<cfelse>460px</cfif>";
				var windowWidth = "<cfif session.isMobile>98%<cfelse>940px</cfif>";
				var windowTitle = "Hero style";
			} else if (Id == 71){
				var windowName = "addPagesToCollectionWindow";
				var windowHeight = "50%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Add Pages";
			} else if (Id == 72){
				var windowName = "pageCollectionDetailWindow";
				var windowHeight = "<cfif session.isMobile>90%<cfelse>66%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>50%</cfif>";
				var windowTitle = "Page Collection Detail";
			} else if (Id == 73){
				var windowName = "heroImagePoolWindow";
				var windowHeight = "<cfif session.isMobile>85%<cfelse>70%</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>55%</cfif>";
				var windowTitle = "Manage Hero Image Pool";
			} else if (Id == 74){
				// Standalone Uppy cropping uploader, opened from TinyMCE's own Insert/Edit Image dialog (Upload tab)
				// for a Post/Page enclosure - see tinyMce.cfm's OpenWindow listener. optArgs is the postId.
				// 2026-09-26: renumbered from 68 - see the comment on adminInterface.cfm's cfcase value=74.
				var windowName = "enclosureUppyUploadWindow";
				<!--- 600px: the Image Quality slider and its size estimate sit above the uploader now (11-05). --->
				var windowHeight = "600px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>550px</cfif>";
				var windowTitle = "Upload Image";
			} else if (Id == 75){
				// Same bridge as 74, for a Post/Page video cover image. optArgs is the postId.
				var windowName = "videoCoverUppyUploadWindow";
				<!--- 600px: the Image Quality slider and its size estimate sit above the uploader now (11-05). --->
				var windowHeight = "600px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>550px</cfif>";
				var windowTitle = "Upload Image";
			} else if (Id == 76){
				// Same bridge as 74, for imageUploader.cfm's generic theme/profile image screens. optArgs is the
				// themeId/userId, otherArgs is the image type (eg. blogBackgroundImage, profilePicture).
				var windowName = "imageUploadUppyUploadWindow";
				<!--- 600px: the Image Quality slider and its size estimate sit above the uploader now (11-05). --->
				var windowHeight = "600px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>550px</cfif>";
				var windowTitle = "Upload Image";
			} else if (Id == 77){
				// Insert/Edit Gradient (Grapick + Pickr) - optArgs is the pageCollectionId (Page Collection hero,
				// entityType='pageCollection' flows in automatically same as the carousel/map windows do) or the
				// postId (TinyMCE Insert > Gradient body-content insert). See gradientEditor.cfm.
				var windowName = "gradientEditorWindow";
				<!--- 11-04 (owner): wider, so the motion buttons sit on one row and the window doesn't scroll as much. --->
				var windowHeight = "<cfif session.isMobile>90%<cfelse>760px</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>860px</cfif>";
				var windowTitle = "Insert/Edit Gradient";
			} else if (Id == 78){
				// Paste Custom Gradient - plain textarea popup opened from within window 77. See
				// gradientPasteEditor.cfm and gradientEditor.cfm's Paste Custom Gradient button.
				var windowName = "gradientPasteEditorWindow";
				var windowHeight = "<cfif session.isMobile>60%<cfelse>340px</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>500px</cfif>";
				var windowTitle = "Paste Custom Gradient";
			} else if (Id == 79){
				// Choose Animation (effect picker, currently Vanta.js) - optArgs is the postId (Post's per-post
				// hero override) or the blogOptionId (site-wide default, entityType='blogOption' set explicitly
				// by Blog Options' "Configure Animation Defaults" button before calling). See
				// heroAnimationEditor.cfm. 2026-10-03: renamed from vantaEditor.cfm/vantaEditorWindow while
				// still dev-only/unmigrated.
				var windowName = "heroAnimationEditorWindow";
				<!--- 2026-10-04: bumped from 680px - BIRDS alone now needs 3 color swatches + 7 numeric sliders
				(the tallest of any effect), on top of the live preview canvas, overlay text/color/font/size
				fields, and the submit row, which made 680px scroll heavily. Still well under a typical 900px+
				desktop viewport height. --->
				var windowHeight = "<cfif session.isMobile>90%<cfelse>850px</cfif>";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>620px</cfif>";
				var windowTitle = "Choose Animation";
			} else if (Id == 80){
				// Hero Cover Image editor - optArgs is the postId. See heroCoverImageEditor.cfm (mirrors
				// videoImageEditor.cfm/Id==18's own sizing).
				var windowName = "heroCoverImageWindow";
				var windowHeight = "640px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>66%</cfif>";
				var windowTitle = "Hero Cover Image";
			} else if (Id == 81){
				// Same Uppy cropping bridge as 74/75/76, for the Hero Cover Image editor. optArgs is the postId.
				// See tinyMce.cfm's OpenWindow listener and heroCoverImageUppyUploadWindow.cfm.
				var windowName = "heroCoverImageUppyUploadWindow";
				<!--- 600px: the Image Quality slider and its size estimate sit above the uploader now (11-05). --->
				var windowHeight = "600px";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>550px</cfif>";
				var windowTitle = "Upload Image";
			}

			// Remove the window if it already exists
			if ($("#" + windowName).length > 0) {
				$("#" + windowName).parent().remove();
			}

			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			$(document.body).append('<div id="' + windowName + '"></div>');
			$("#" + windowName).kendoWindow({
				title: windowTitle,
				// The search window can't be set to full screen per design.
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				iframe: false,
				resizable: <cfif session.isMobile>false<cfelse>true</cfif>,
				draggable: <cfif session.isMobile>false<cfelse>true</cfif>,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: windowWidth,
				height: windowHeight,// We must leave room if the user wants to select a bunch of categories.
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: {
					// window.currentEnclosureEntityType is set by enclosureImageEditor.cfm right before it opens the
					// carousel/map creation windows (3/19/20) from the tinyMCE toolbar - those windows' own 4 argument
					// slots are already fully used (Id/optArgs/otherArgs/otherArgs1), so this is a 5th, always-optional
					// signal read by azureMap.cfm and the carousel window content to tell a Page Collection's hero
					// enclosure apart from a Post's, without touching any of the other ~80 callers of this function.
					url: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/adminInterface.cfm?adminInterfaceId=" + Id + "&optArgs=" + optArgs + "&otherArgs=" + otherArgs + "&otherArgs1=" + otherArgs1 + "&entityType=" + (window.currentEnclosureEntityType || ''),
					cache: false
				},// Unlike every other window above, this one was still using a relative path with no cache-busting -- the browser was happily reusing whatever it first fetched for a given adminInterfaceId (e.g. the Error Log grid), even after the server-side file changed. Now absolute (same fix already applied elsewhere in this function) plus content.cache:false so Kendo always appends a cache-busting param and refetches fresh content every time a window opens.
			refresh: function() { galaxieGlightboxRefresh(); },
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					$("#" + windowName).kendoWindow('destroy');
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.

			// The standalone Uppy uploaders (74/75/76/81) must float above TinyMCE's own still-open
			// "Insert/Edit Image" dialog and above whichever Kendo window the admin clicked last (eg. the Post
			// Enclosure window). A fixed z-index of 100000 stopped working once Kendo's own counter climbed past
			// it, so raise to one step above the highest visible window instead, and again on each mousedown.
			if (Id == 74 || Id == 75 || Id == 76 || Id == 81){
				var uploadWindow = $("#" + windowName).closest('.k-window');
				var raiseUploadWindow = function(){
					var topZ = 100000;
					$('.k-window:visible, .tox-dialog-wrap:visible').each(function(){
						var z = parseInt($(this).css('zIndex'), 10);
						if (!isNaN(z) && z > topZ) { topZ = z; }
					});
					uploadWindow.css('zIndex', topZ + 10);
				};
				raiseUploadWindow();
				uploadWindow.on('mousedown', raiseUploadWindow);
			}

		}//..function createAdminInterfaceWindow(Id, optArgs, otherArgs, otherArgs1) {

		<!--- The Site Wizard in a window over the administration page (owner, 2026-12-13: "make the site wizard pop up in a new window").
		admin/setup.cfm is its own page (it loads a newer Kendo UI than the admin), so the window shows it in a frame (?inWindow=1).
		Its Back to administration link, the window's X and Done close it; when the wizard saved anything, the admin page reloads
		so it shows the new name, look and Up next. Every link to admin/setup.cfm on the page opens it here. A brand new blog's first
		visit still goes to the full page (includes/templates/admin/index.cfm). --->
		var galaxieSiteWizardChanged = false;
		function openSiteWizard() {
			var existing = $("#siteWizardWindow").data("kendoWindow");
			if (existing) { existing.toFront(); return; }
			galaxieSiteWizardChanged = false;
			var win = $('<div id="siteWizardWindow"></div>').appendTo("body").kendoWindow({
				title: "Site Wizard",
				iframe: true,
				content: "<cfoutput>#application.baseUrl#</cfoutput>/admin/setup.cfm?inWindow=1",
				width: "95%",
				height: "92%",
				modal: true,
				actions: ["Maximize", "Close"],
				close: function () {
					var w = this, reload = galaxieSiteWizardChanged;
					setTimeout(function () { try { w.destroy(); } catch (e) {} if (reload) { window.location.reload(); } }, 0);
				}
			}).data("kendoWindow");
			win.center().open();
			<cfif session.isMobile>win.maximize();</cfif>
		}
		window.addEventListener("message", function (e) {
			if (e.origin !== window.location.origin || !e.data || typeof e.data !== "object") { return; }
			if (e.data.galaxieSiteWizard === "saved") { galaxieSiteWizardChanged = true; }
			if (e.data.galaxieSiteWizard === "close" || e.data.galaxieSiteWizard === "done") {
				if (e.data.galaxieSiteWizard === "done") { galaxieSiteWizardChanged = true; }
				var w = $("#siteWizardWindow").data("kendoWindow"); if (w) { w.close(); }
			}
		});
		$(document).on("click", 'a[href$="/admin/setup.cfm"]', function (e) {
			if (e.ctrlKey || e.metaKey || e.shiftKey || e.button === 1) { return; }
			e.preventDefault(); openSiteWizard();
		});

		<!--- A setting in Blog Options or Blog Settings opened from the admin home's search (2026-12-11): the field to show in its
		section, which the caller has already opened. target is the field's id, or "h-" and the letters of a heading in the section.
		Gives back the field's row (or the heading), lit up for a moment, or the section when it isn't there or is hidden. --->
		function galaxieSettingSpot(section, target) {
			var spot = $();
			if (target && target.indexOf("h-") === 0) {
				var letters = target.substring(2);
				spot = section.find("h4.adminBlockHeading").filter(function() { return $(this).text().replace(/[^A-Za-z]/g, "").toLowerCase() === letters; }).first();
			} else if (target) {
				var field = document.getElementById(target);
				if (field && section[0].contains(field)) {
					spot = $(field).closest("tr");
					if (!spot.length) { spot = $(field); }
					<!--- A Kendo widget hides the input itself; its wrapper is what shows. --->
					if (!$(field).is(":visible") && !spot.is(":visible")) { spot = $(); }
				}
			}
			if (!spot.length || !spot.is(":visible")) { return section; }
			if (!document.getElementById("galaxieSettingFoundStyle")) {
				$("<style id='galaxieSettingFoundStyle'>.galaxieSettingFound > td, h4.galaxieSettingFound, div.galaxieSettingFound { box-shadow: inset 0 0 0 9999px rgba(0, 140, 186, .2); }</style>").appendTo("head");
			}
			spot.addClass("galaxieSettingFound");
			setTimeout(function() { spot.removeClass("galaxieSettingFound"); }, 3500);
			try { if (field && $(field).is(":visible")) { setTimeout(function() { field.focus({ preventScroll: true }); }, 600); } } catch (e) {}
			return spot;
		}
		
		// A click in a window while the focus is still in another window (owner 11-02: the Scene editor opened from the Hero
		// editor, whose TinyMCE box kept the focus). Kendo then focuses the clicked window a moment later, and that closed a
		// dropdown with a search box the moment it opened: the search box is outside the window. Moving the focus into the
		// window first, before Kendo sees the click, means Kendo has nothing to do later.
		document.addEventListener('mousedown', function (e) {
			var win = e.target.closest ? e.target.closest('.k-window') : null;
			var active = document.activeElement;
			if (win && active && active !== document.body && active !== win && !win.contains(active)) {
				win.focus({ preventScroll: true });
			}
		}, true);

		// A Pickr color picker opens above every window (12-05, owner: the Vanta waves color picker didn't pop up again). Its CSS
		// z-index (30100 in the editors) is fixed, but the windows' z-index keeps climbing: an upload window is lifted past 100000
		// (above), and every window opened after it stacks higher still. So on each show, put the picker one step above the
		// highest visible window or dialog. Use: pickr.on("show", galaxieRaisePickr).
		function galaxieRaisePickr() {
			var instance = arguments[arguments.length - 1];
			if (!instance || typeof instance.getRoot !== "function") { return; }
			var topZ = 30100;
			$('.k-window:visible, .tox-dialog-wrap:visible').each(function(){
				var z = parseInt($(this).css('zIndex'), 10);
				if (!isNaN(z) && z > topZ) { topZ = z; }
			});
			instance.getRoot().app.style.setProperty('z-index', String(topZ + 10), 'important');
		}

		// Edit picture (11-05, owner): the hero picture or the cover, opened in the Upload Image window's editor (crop, rotate, flip) and
		// saved as a new upload, so the share crops, WebP and the quality slider all apply. The Hero and Cover windows' ribbons call it.
		<!--- Whose hero the open Hero window edits (2026-12-09, one pipeline for every hero): a Page Collection's while
		window.currentEnclosureEntityType is 'pageCollection' (enclosureImageEditor.cfm), else a post's. Adds postId or pageCollectionId
		to data for the api/Posts.cfc hero calls, which take either (models/services/Heroes.cfc ownerFromRequest). --->
		function galaxieHeroOwnerData(id, data) {
			data = data || {};
			if (window.currentEnclosureEntityType === "pageCollection") { data.pageCollectionId = id; } else { data.postId = id; }
			return data;
		}
		function galaxieReloadHeroOwnerPreview(id) {
			if (window.currentEnclosureEntityType === "pageCollection") {
				try { reloadPageCollectionHeroPreview(id); } catch (e) {}
				try { $("#configurePageCollectionsWindow").data("kendoWindow").refresh(); } catch (e) {}
			} else {
				try { reloadEnclosureThumbnailPreview(id); } catch (e) {}
			}
		}
		function galaxieEditPicture(target, postId, csrfToken) {
			var say = function (title, message) { $.when(kendo.ui.ExtAlertDialog.show({ title: title, message: message, icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })); };
			jQuery.ajax({
				type: "post", dataType: "json",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getHeroPictures",
				data: galaxieHeroOwnerData(postId, { csrfToken: csrfToken })
			}).done(function (result) {
				if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) { result = {}; } }
				var url = target === "cover" ? result.coverPicture : result.heroPicture;
				if (!url) {
					say("Nothing to edit", target === "cover"
						? "This post has no cover yet. Add one with the Image button first."
						: "The hero isn't a single picture (it is a moving hero, scene, video, map or carousel), so there is no picture to edit. A cover can be edited in the Cover window.");
					return;
				}
				<!--- Only pictures on this blog: another site's won't load into the editor (11-05, owner). --->
				var external = false;
				try { external = new URL(url, window.location.href).origin !== window.location.origin; } catch (e) {}
				if (external) {
					say("Can't edit this picture", "We can only edit pictures uploaded to this blog. This one is linked from another site. To edit it, save it to your computer and upload it with the Image button; you can crop, rotate or flip it as it uploads.");
					return;
				}
				fetch(url, { credentials: "same-origin" }).then(function (r) {
					if (!r.ok) { throw new Error(r.status); }
					return r.blob();
				}).then(function (blob) {
					var file = (url.split("?")[0].split("/").pop() || "picture.jpg");
					var dot = file.lastIndexOf(".");
					var name = (dot > 0 ? file.substring(0, dot) : file) + "-edited" + (dot > 0 ? file.substring(dot) : ".jpg");
					window.galaxiePendingEditPicture = { windowSelector: target === "cover" ? "heroCoverImageUppyUploadWindow" : "enclosureUppyUploadWindow", blob: blob, name: name };
					createAdminInterfaceWindow(target === "cover" ? 81 : 74, postId);
				}).catch(function () {
					say("Can't open this picture", "This picture can't be opened for editing here, probably because it is on another site. Save it to your computer, then upload it with the Image button and edit it as it uploads.");
				});
			}).fail(function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } });
		}

		// A message box for the admin windows (2026-11-14). Sign-in Options, Comment Reply and Trusted Commenters called alert2,
		// but it was only defined inside the Scene wizard, so their messages ("Saved", "Not saved", "The domain is missing"...)
		// never showed and the button seemed to do nothing. The title and message are plain text.
		// A taller box for a longer message (2026-11-19, owner): the dialog's own height cut off three lines and hid them behind a scroll bar.
		// Roughly 60 characters fit on a line; the box grows with the lines, within reason. An explicit height still wins.
		function galaxieDialogHeight(message, height) {
			if (height) { return height; }
			var lines = Math.ceil(String(message || "").length / 60);
			return lines <= 2 ? "" : Math.min(180 + lines * 26, 420) + "px";
		}

		function alert2(title, message, height) {
			var text = function (s) { return $('<div/>').text(s || '').html(); };
			var options = { title: text(title), message: text(message), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" };
			var h = galaxieDialogHeight(message, height);
			if (h) { options.height = h; }
			$.when(kendo.ui.ExtAlertDialog.show(options));
		}

		// "Saved" (2026-11-16, owner): a notification that goes away by itself (assets/js/galaxieNotify.js) instead of a box that needs
		// OK, and then whatever came after OK (closing the window...) happens straight away. The old box if notifications aren't
		// loaded. The message is plain text.
		function galaxieSaved(message, then) {
			var after = function () { if (typeof then === "function") { then(); } };
			if (typeof window.galaxieNotify === "function") { galaxieNotify("Saved", message, "success"); after(); return; }
			$.when(kendo.ui.ExtAlertDialog.show({ title: "Saved", message: $('<div/>').text(message || '').html(), icon: "k-ext-information" })).done(after);
		}

		// Asks before anything is deleted or removed (owner 11-02: every Delete or Remove asks first). onYes runs only when Yes
		// is pressed. The title and message are plain text.
		function galaxieConfirm(title, message, onYes, height, onNo) {
			var text = function (s) { return $('<div/>').text(s || '').html(); };
			// height is optional (eg. "250px"), for a longer message; onNo is optional too (2026-11-15).
			var options = { title: text(title), message: text(message), icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" };
			var h = galaxieDialogHeight(message, height);
			if (h) { options.height = h; }
			$.when(kendo.ui.ExtYesNoDialog.show(options)).done(function (answer) {
				if (answer && answer['button'] === 'Yes') { onYes(); } else if (typeof onNo === "function") { onNo(); }
			});
		}

		// A test site (Is Production unchecked, 2026-12-23, owner): asks whether to send a test copy of a post's email, which the server
		// sends only to the blog's own address. Don't send is first and has the focus. then(true or false) runs after the answer.
		function galaxieAskTestEmail(then) {
			var message = "<b>This is a test site.</b> Send a test copy of this post's email? It goes only to the blog's own address. Your subscribers won't get it.";
			var answer = function (send) { return function () { $("#extYesNoDialog").data("kendoExtDialog").close(); then(send); }; };
			var buttons = function () { return $("#extYesNoDialog").parent().find(".k-ext-dialog-buttons .k-button"); };
			kendo.ui.ExtYesNoDialog.show({
				title: "Send a test email?",
				message: message,
				icon: "k-ext-question",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
				height: galaxieDialogHeight(message) || "215px",
				buttons: [{ name: "Don't send", click: answer(false) }, { name: "Send test copy", click: answer(true) }],
				activate: function () { buttons().first().trigger("focus"); }
			});
			// The dialog's buttons are 100px wide, too narrow for these labels.
			buttons().css({ width: "auto", padding: "4px 14px" }).first().addClass("k-primary");
		}

		// When hero media is saved (owner 11-02): if the post's hero is a kind that Google and the social sites can't show as a picture
		// (a scene, video, map, carousel, gradient or animation) and there is no cover image yet, say what a cover image is for and offer
		// the Hero Cover Image editor (window 80). The server decides (ProxyController getCoverImageReminder). It asks on every hero save
		// until the post has a cover image (owner, 11-02: posts are rarely saved again, so once per post was too little).
		function galaxieCoverImageReminder(postId, csrfToken) {
			if (!(postId > 0)) { return; }
			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getCoverImageReminder",
				data: galaxieHeroOwnerData(postId, { csrfToken: csrfToken }),
				dataType: "json",
				success: function (result) {
					if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) { return; } }
					<!--- A picture hero was saved and the post still has a cover, which cards and sharing no longer use (11-05, owner): ask
					whether to remove it, never remove it on its own. Keeping it is fine: it is used again if the hero changes. --->
					if (result && result.unusedCover) {
						$.when(kendo.ui.ExtYesNoDialog.show({
							title: "Remove the old cover?",
							message: "Your hero picture is now what cards and sharing show, so the post's cover is not used. Remove the cover? If you keep it, it is used again if you change the hero to something that isn't a picture. The picture file stays on the server either way.",
							icon: "k-ext-question",
							width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>"
						})).done(function (answer) {
							if (!answer || answer['button'] !== 'Yes') { return; }
							jQuery.ajax({
								type: "post",
								url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=removeHeroCoverImage",
								data: galaxieHeroOwnerData(postId, { csrfToken: csrfToken }),
								dataType: "json"
							}).always(function () {
								galaxieReloadHeroOwnerPreview(postId);
								try { galaxieRefreshHeroEditorPreview(); } catch (e) {}
							});
						});
						return;
					}
					if (!result || !result.needed) { return; }
					$("#coverImageReminderWindow").each(function () { var w = $(this).data("kendoWindow"); if (w) { w.destroy(); } });
					var box = $('<div id="coverImageReminderWindow" style="padding: 4px 6px;"></div>').appendTo("body");
					var add = $('<button type="button" class="k-button k-primary">Add a cover image</button>');
					var later = $('<button type="button" class="k-button">Not now</button>');
					box.append(
						$("<p></p>").text("This post's hero is " + result.kind + ". It looks good on your site, but Google, Facebook, LinkedIn, X and other sites can't show it as a picture. When someone shares the post, or it comes up in search results, they show your theme's logo instead."),
						<!--- Cards show a video, map or carousel itself, so for those the cover is only for sharing and search (11-05, owner). A video's
						own cover (its poster) is shared too, so the reminder doesn't ask once a video has one. --->
						$("<p></p>").text(/video|map|carousel/.test(result.kind)
							? "A cover image is a still picture used in those places: the link preview when the post is shared, and search results. Cards on your home page and in lists still show " + result.kind + ", and so does the post's own page."
								+ (result.kind === "a video" ? " A cover for the video itself (the picture before it plays) does the same job: add one with the Upload video image cover button in the Hero editor." : "")
							: "A cover image is a still picture used in those places: the link preview when the post is shared, search results, and the post's card on your home page and in lists. The post's own page still shows " + result.kind + "."),
						$("<p></p>").text("A landscape picture works best, about 1200 by 630 pixels. You can also add one later: open the post's Hero editor (the enclosure editor) and click its Cover Image button."),
						$('<div style="display: flex; gap: 8px; margin-top: 12px;"></div>').append(add, later));
					var win = box.kendoWindow({
						title: "Add a cover image?",
						width: <cfif session.isMobile>"95%"<cfelse>"480px"</cfif>,
						modal: true,
						actions: ["Close"],
						close: function () { setTimeout(function () { var w = box.data("kendoWindow"); if (w) { w.destroy(); } }, 0); }
					}).data("kendoWindow");
					win.center().open();
					add.on("click", function () { win.close(); createAdminInterfaceWindow(80, postId); });
					later.on("click", function () { win.close(); });
				}
			});
		}
		// The saves of a post's hero media in the main hero pipeline (owner 11-02): made while the Hero editor (window 13) is open, from
		// it or the windows it opens (gradient, animation, map, carousel, Scene, a video address, the parallax hero). Each sends the
		// postId and csrfToken; a map in the post's text (isEnclosure false) and removing the parallax hero or the scene don't count.
		// Video uploads (Uppy, not jQuery) call galaxieCoverImageReminder themselves.
		$(document).ajaxSuccess(function (e, xhr, settings) {
			if (!$("#postEnclosureWindow").length) { return; }
			var url = settings.url || '';
			var found = /[?&]method=(savePostHeroGradient|savePostHeroAnimation|saveMap|saveMapRoute|saveCarousel|saveExternalMediaEnclosure|setPostScene|savePostHeroParallax|saveJourney)(&|$)/.exec(url);
			if (!found) { return; }
			var all = url + '&' + (typeof settings.data === 'string' ? settings.data : '');
			var get = function (name) {
				var m = new RegExp('(?:^|[?&])' + name + '=([^&]*)').exec(all);
				try { return m ? decodeURIComponent(m[1].replace(/\+/g, ' ')) : ''; } catch (err) { return ''; }
			};
			if (/^saveMap/.test(found[1]) && get('isEnclosure') !== 'true') { return; }
			if (found[1] === 'savePostHeroParallax' && get('remove') === 'true') { return; }
			if (found[1] === 'setPostScene' && !get('alias')) { return; }
			var postId = parseInt(get('postId'), 10);
			if (postId > 0 && get('csrfToken')) { setTimeout(function () { galaxieCoverImageReminder(postId, get('csrfToken')); }, 800); }
		});

		// Administrative Interface window helpers --------------------------------------------------------------------

		// The mobile app has a dedicated button to close the window as the x at the top of the window is small and hard to see 
		function closeAdminInterfaceWindow(Id){
			
			// Get the window name (id)
			if (Id == 1){
				var windowName = "recentCommentsGridWindow";
			} else if (Id == 2){
				var windowName = "commentDetailWindow";
			} else if (Id == 3){
				var windowName = "galleryWindow";
			} else if (Id == 4){
				var windowName = "galleryItemsWindow";
			} else if (Id == 5){
				var windowName = "postsWindow";
			}
			
			// Close the window
			$("#adminInterfaceWindow").kendoWindow();
			var adminInterfaceWindow = $("#" + windowName).data("kendoWindow");
			setTimeout(function() {
			  $("#" + windowName).kendoWindow('destroy');
			}, 500);
		}
	</cfif><!---<cfif pageTypeId eq 2>--->
	
		// Content output preview window ----------------------------------------------------------
		function createContentOutputPreviewWindow(optArgs, otherArgs, otherArgs1) {
			/* Note: optArgs generally is the theme id, otherArgs is the template, and otherArgs is if this is a mobile device. The arguments were meant to be generic. */
			
			// Initialize non required args
			otherArgs1 = typeof otherArgs1 !== 'undefined' ? otherArgs1 : '';
			
			// Set the window name, title, height and width
			if (otherArgs == 'CompositeHeaderDesktop'){
				var windowName = "headerPreviewDesktopWindow";
				var windowTitle = "Desktop Header Preview";
				var windowHeight = "33%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>33%</cfif>";
			} else if (otherArgs == 'CompositeHeaderMobile'){
				var windowName = "headerPreviewMobilepWindow";
				var windowTitle = "Mobile Header Preview";
				var windowHeight = "<cfif session.isMobile>85%<cfelse>75%</cfif>%";
				var windowWidth = "<cfif session.isMobile>95%<cfelse>85%</cfif>";
			}
			
			// Remove the window if it already exists
			if ($("#" + windowName).length > 0) {
				$("#" + windowName).parent().remove();
			}

			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			$(document.body).append('<div id="' + windowName + '"></div>');
			$("#" + windowName).kendoWindow({
				title: windowTitle,
				// The search window can't be set to full screen per design.
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				iframe: false,
				resizable: <cfif session.isMobile>false<cfelse>true</cfif>,
				draggable: <cfif session.isMobile>false<cfelse>true</cfif>,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: windowWidth,
				height: windowHeight,// We must leave room if the user wants to select a bunch of categories.
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/contentOutputPreview.cfm?optArgs=" + optArgs + "&otherArgs=" + otherArgs + "&otherArgs1=" + otherArgs1,// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					$("#" + windowName).kendoWindow('destroy');
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.
						  
		}//..function createContentOutputPreviewWindow(Id, optArgs, otherArgs, otherArgs1) {
		
		// Note: comments are either provided with the Galaxi Blog interface, or disqus. We need to open up new kendo windows for each interface.
	<cfif application.includeDisqus>
		// Disqus comment window ---------------------------------------------------------------------------------------
		function createDisqusWindow(Id, alias, url) {

			// Remove the window if it already exists
			if ($("#disqusWindow").length > 0) {
				$("#disqusWindow").parent().remove();
			}


			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			$(document.body).append('<div id="disqusWindow"></div>');
			$('#disqusWindow').kendoWindow({
				title: <cfoutput>"#encodeForJavaScript(application.blog.t('comments.heading'))#"</cfoutput>,
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				resizable: <cfif session.isMobile>false<cfelse>true</cfif>,
				draggable: <cfif session.isMobile>false<cfelse>true</cfif>,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: <cfif session.isMobile>getContentWidthPercent()<cfelse>(getContentWidthPercentAsInt()-5 + '%')</cfif>,
				height: "<cfif session.isMobile>95<cfelse>60</cfif>%",
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/disqus.cfm?id=" + Id + '&alias=' + alias + '&url=' + url,// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					$('#disqusWindow').kendoWindow('destroy');
				}
			</cfif>
			}).data('kendoWindow').center();
		}//..function createDisqusWindow(Id, alias, url) {
		
		// The mobile app has a dedicated button to close the window as the x at the top of the window is small and hard to see 
		function closeDisqusWindow(){
			$("#disqusWindow").kendoWindow();
			var disqusWindow = $("#disqusWindow").data("kendoWindow");
			setTimeout(function() {
			  disqusWindow.destroy();
			}, 500);
		}
	</cfif><!---<cfif application.includeDisqus>--->
		// Add comment window (note: even when including Disqus, this must be here as it is used for the contact form. ------------------------------------------------
		<!--- replyTo (2026-10-22): the comment a reply answers, from the Reply link under it. --->
		function createAddCommentSubscribeWindow(Id, uiElement, isMobile, replyTo) {

			// Remove the window if it already exists
			if ($("#addCommentWindow").length > 0) {
				$("#addCommentWindow").parent().remove();
			}

			// Set uiElement vars
			if (uiElement == 'addComment'){
				if (isMobile){
					var windowHeight = '95%'
					var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('form.addComment'))#"</cfoutput>;
				} else {  
					var windowHeight = '65%'
					var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('form.addComment'))#"</cfoutput>;
				}
			} else if (uiElement == 'subscribe') {
				if (isMobile){
					var windowHeight = '60%'
					var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('subscribe.button'))#"</cfoutput>;
				} else {
					var windowHeight = '35%'
					var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('subscribe.button'))#"</cfoutput>;
				}
			} else if (uiElement == 'contact') {
				if (isMobile){
					var windowHeight = '95%'
					var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('contact.button'))#"</cfoutput>;
				} else {
					var windowHeight = '65%'
					var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('contact.button'))#"</cfoutput>;
				}
			}

			// Typically we would use a div outside of the script to attach the window to, however, since this is inside of a function call, we are going to dynamically create a div via the append js method. If we were to use a div outside of this script, lets say underneath the 'mainBlog' container, it would cause wierd problems, such as the page disappearing behind the window.
			if (uiElement == 'addComment' && replyTo){ var windowTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('comments.reply'))#"</cfoutput>; }
			$(document.body).append('<div id="addCommentWindow"></div>');
			$('#addCommentWindow').kendoWindow({
				title: windowTitle,
				actions: [<cfoutput>#kendoWindowIcons#</cfoutput>],
				modal: false,
				resizable: <cfif session.isMobile>false<cfelse>true</cfif>,
				draggable: <cfif session.isMobile>false<cfelse>true</cfif>,
				// For desktop, we are subtracting 5% off of the content width setting found near the top of this template.
				width: <cfif session.isMobile>getContentWidthPercent()<cfelse>(getContentWidthPercentAsInt()-5 + '%')</cfif>,
				height: windowHeight,
				iframe: false, // don't  use iframes unless it is content derived outside of your own site. 
				content: "<cfoutput>#application.baseUrl#</cfoutput>/includes/windows/addCommentSubscribe.cfm?id=" + Id + '&uiElement=' + uiElement + (replyTo ? '&replyTo=' + encodeURIComponent(replyTo) : ''),// Make sure to create an absolute path here. I had problems with a cached index.cfm page being inserted into the Kendo window probably due to the blogCfc caching logic. 
			<cfif session.isMobile>
				animation: {
					close: {
						effects: "slideIn:right",
						reverse: true,
						duration: 500
					},
				}
			<cfelse>
				close: function() {
					$('#addCommentWindow').kendoWindow('destroy');
				}
			</cfif>
			}).data('kendoWindow').center();// Center the window.
		}//..function createAddCommentSubscribeWindow(Id, uiElement, isMobile) {
		
		// The mobile app has a dedicated button to close the window as the x at the top of the window is small and hard to see 
		function closeAddCommentSubscribeWindow(windowName){
			//alert(windowName)
			$("#addCommentWindow").kendoWindow();
			var addCommentWindow = $("#addCommentWindow").data("kendoWindow");
			setTimeout(function() {
			  addCommentWindow.destroy();
			}, 500);
		}
						  
		//**************************************************************************************************************
		// Ajax functions 
		//**************************************************************************************************************

		// Captcha -----------------------------------------------------------------------------------------------------
		// This function is used by multiple templates, including the add comments and subscribe interfaces.
		function checkCaptcha(captchaText, captchaHash){
			// Submit form via AJAX.
			$.ajax(
				{
					type: "get",
					url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=validateCaptcha",
					data: {
						captchaText: captchaText,
						captchaHash: captchaHash
					},
					dataType: "json",
					cache: false,
					success: function(data) {
						setTimeout(function () {
							checkCaptchaResult(data);
						// Setting this lower than 500 causes some issues.
						}, 500);
					}
				}
			);
		}//..function checkCaptcha(captchaText, captchaHash){

		// Post Comment ------------------------------------------------------------------------------------------------
		// Invoked via the addCommentSubscribe.cfm window after Kendo validation occurs.
		var postCommentSubscribeSending = false;
		function postCommentSubscribe(postId, uiInterface){
			// One send at a time (2026-12-28): a second click while the first is on its way would send it again, or say the captcha is wrong.
			if (postCommentSubscribeSending){
				return false;
			}
			postCommentSubscribeSending = true;
			// alert('postCommentSubscribe interface:' + uiInterface);
			// Note: the subscribe functionality uses the same logic as postComment with an empty comment and a comment only flag.
			// Get the value of the forms
			var postTitle = $( "#postTitle" ).val();
			var uiInterface = uiInterface;
			var commenterName = $( "#commenterName" ).val();
			var commenterEmail = $( "#commenterEmail" ).val();
			var commenterWebSite = $( "#commenterWebSite" ).val();
			var comments = $( "#comments" ).val();
			// A comment or message may quote code (5.03): it is sent past Global Script Protection (bypassScriptProtection), and
			// ProxyController.postCommentSubscribe decodes it. It is encoded for HTML before it is saved or emailed.
			comments = bypassScriptProtection(comments);
		<cfif application.useCaptcha and not application.Udf.isLoggedIn()>
			var captchaText = $( "#captchaText" ).val();
			var captchaHash = $( "#captchaHash" ).val();
		</cfif>
			var rememberMe = $('#rememberMe').is(':checked')
			var subscribe = $('#subscribe').is(':checked')  // checkbox boolean value.

			// Handle specific uiInteface arguments
			if (uiInterface == 'addComment'){
				windowName = "addCommentWindow";
				pleaseWaitMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.postingComment'))#"</cfoutput>;
			} else if (uiInterface == 'subscribe'){
				windowName = "addCommentSubWindow";
				pleaseWaitMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.subscribing'))#"</cfoutput>;
			} else if (uiInterface == 'contact'){
				windowName = "contactWindow";
				pleaseWaitMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.sendingMessage'))#"</cfoutput>;
			}

			// Submit form via AJAX.
			$.ajax({
				type: 'post', 
				// This posts to the proxy controller as it needs to have session vars and performs client side operations.
				url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=postCommentSubscribe",
				data: {
					postId: postId,
					uiInterface: uiInterface,
				<cfif application.logVisitors and isDefined("AnonymousUserDbObj")>
					anonymousUserId: <cfoutput>#AnonymousUserDbObj.getAnonymousUserId()#</cfoutput>,
				</cfif>
					postTitle: postTitle,
					commenterName: commenterName,
					commenterEmail: commenterEmail,
					commenterWebSite: commenterWebSite,
					comments: comments,
					<cfif application.useCaptcha and not application.Udf.isLoggedIn()>
					captchaText: captchaText,
					captchaHash: captchaHash,
					</cfif>
					subscribe: subscribe,
					rememberMe: rememberMe,
					parentCommentId: $('#parentCommentId').val() || 0
				},//..data: {
				dataType: "json",
				cache: false,
				success: function(data) {
					// Note: allow around 1/4 of a second before posting.
					setTimeout(function () {
						//alert('success');
						postCommentSubscribeResponse(data, uiInterface);
					}, 250);//..setTimeout(function () {
				},//..success: function(data) {
				// No answer, or an error on the server (2026-12-28): say so. It used to end in silence.
				error: function() {
					setTimeout(function () {
						postCommentSubscribeSending = false;
						kendo.ui.ExtWaitDialog.hide();
						newCaptchaAfterError();
						$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('js.errorsFound'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('js.notConfirmed'))#"</cfoutput>, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px" }));
					}, 250);
				},//..error: function() {
				timeout: 60000
			});//..$.ajax({

			// Open the please wait window. Note: the ExtWaitDialog's are based upon an open source project and not a part of the Kendo official library. I prefer this design over Kendo's dialog offerings. I have extended this library with some of my own designs.
			$.when(kendo.ui.ExtWaitDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('search.wait'))#"</cfoutput>, message: pleaseWaitMessage, icon: "k-ext-information" }));
			// The wait window stays until the server answers (2026-12-28). It used to close after 2 seconds whatever happened: that also closed
			// the "sent" message early, and a slower answer left nothing on the screen.
			// Return false in order to prevent any potential redirection.
			return false;
		}//..function postCommentSubscribe(postId, uiInterface){

		// The server uses a captcha once, so after an error the visitor gets a new one, checked from the start (2026-12-28).
		function newCaptchaAfterError(){
			if ($("#captchaText").length && typeof captchaTextDs !== "undefined"){
				sessionStorage.setItem("postButtonClicked", "false");
				sessionStorage.setItem("captchaValidated", "");
				sessionStorage.setItem("captchaValidatedValue", "");
				captchaTextDs.read();
			}
		}

		function postCommentSubscribeResponse(response, uiInterface){
			// alert('postCommentSubscribeResponse interface: ' + uiInterface);
			// Extract the data in the response.
			// General vars	
			var postId = response.postId;
			var success = response.success;
			// Error vars
			var validName = response.validName;
			var validEmail = response.validEmail;
			var validWebsite = response.validWebsite;
			var validComment = response.validComment;
			var errorMessage = response.errorMessage;
			// Database vars (placeholder for the next version).
			var dbSuccess = response.dbSuccess;
			var dbErrorMessage = response.dbErrorMessage;
			// Subscribe args
			var alreadySubscribed = response.alreadySubscribed;
			// Email args
			var adminEmailedNewComment = response.adminEmailedNewComment;
			// A trusted commenter's comment is approved straight away (2026-11-07), though the owner is still emailed about it.
			// 2026-12-07: a signed-in admin's comment is approved too; the server doesn't email the owner exactly then.
			var autoApproved = response.autoApproved === true || (uiInterface == 'addComment' && response.adminEmailedNewComment === false);
			var confirmationEmailSent = response.confirmationEmailSent;
			var newCommentEmailSentToPostSubscribers = response.newCommentEmailSentToPostSubscribers;

			// Catch errors
			if (!success){
				postCommentSubscribeSending = false;
				kendo.ui.ExtWaitDialog.hide();
				if (response.validCaptcha === false){
					newCaptchaAfterError();
				}
				// Set the error message
				var errorMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.errorsFound'))#"</cfoutput>;
				if (!validName){
					var errorMessage = errorMessage + <cfoutput>"#encodeForJavaScript(application.blog.t('js.nameRequired'))#"</cfoutput>;
				}
				if (!validEmail){
					var errorMessage = errorMessage + <cfoutput>"#encodeForJavaScript(application.blog.t('js.emailRequired'))#"</cfoutput>;
				}
				if (!validWebsite){
					var errorMessage = errorMessage + <cfoutput>"#encodeForJavaScript(application.blog.t('js.websiteInvalid'))#"</cfoutput>;
				}
				if (!validComment){
					var errorMessage = errorMessage + <cfoutput>"#encodeForJavaScript(application.blog.t('js.commentRequired'))#"</cfoutput>;
				}
				// The captcha is checked again on the server when the form is sent (2026-10-12).
				if (response.validCaptcha === false){
					var errorMessage = errorMessage + <cfoutput>"#encodeForJavaScript(application.blog.t('js.captchaMismatch'))#"</cfoutput>;
				}
				// Nothing could be saved, such as a comment on a post that isn't taking comments (2026-10-31).
				if (dbSuccess === false && dbErrorMessage){
					var errorMessage = errorMessage + ' ' + $("<div/>").text(dbErrorMessage).html() + '<br/>';
				}
				if (!errorMessage){
					var errorMessage = errorMessage + ' ' + errorMessage + '<br/>';
				}
				// Raise the error message.
				$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('js.errorsFound'))#"</cfoutput>, message: errorMessage, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
					).done(function () {
					// Do nothing
				});		
			
			// Display a success message.	
			} else { 
			
				// Create the success message.
				// The moderateComments will be returned either as 'YES/NO'. 
				var moderateComments = '<cfoutput>#application.commentModeration ? "YES" : "NO"#</cfoutput>';
				if (uiInterface == 'addComment'){
					if (moderateComments == 'YES' && !autoApproved){ // a signed-in admin's comment is approved straight away (2026-10-22)
						// Waiting for approval, even when the email about it couldn't be sent (2026-12-04).
						var successTitle = adminEmailedNewComment ? <cfoutput>"#encodeForJavaScript(application.blog.t('js.sentToModerator'))#"</cfoutput> : <cfoutput>"#encodeForJavaScript(application.blog.t('js.commentSent'))#"</cfoutput>;
						var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.commentForApproval'))#"</cfoutput>;
					} else  {
						var successTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('js.commentPostedTitle'))#"</cfoutput>;
						// Live updates (2026-11-07) show it on the page in a moment; without them, the page has to be refreshed.
						if (window.galaxiePulse && galaxiePulse.isOn()) {
							var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.commentPosted'))#"</cfoutput>;
							galaxiePulse.check();
						} else {
							var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.commentPostedRefresh'))#"</cfoutput>;
						}
					}
					// The Subscribe box (2026-12-10): a new address is asked to confirm by email before it gets the new comments.
					if (confirmationEmailSent){
						successMessage += ' ' + <cfoutput>"#encodeForJavaScript(application.blog.t('subscribe.checkEmailPost'))#"</cfoutput>;
					}
				} else if (uiInterface == 'addComment'){
					var windowName = "addCommentWindow";
					var successTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('js.subscribed'))#"</cfoutput>;
					var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.subscribedThread'))#"</cfoutput>;
				} else if (uiInterface == 'contact'){
					var windowName = "contactWindow";
					var successTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('js.emailSent'))#"</cfoutput>;
					var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.messageSent'))#"</cfoutput>;
				} else if (uiInterface == 'subscribe'){
					var windowName = "addCommentSubWindow";
					// Determine the message based upon the data sent from the server
					if (alreadySubscribed){
						var successTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('js.subscribed'))#"</cfoutput>;
						var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.thanksSubscribing'))#"</cfoutput>;
					} else if (confirmationEmailSent){
						var successTitle = <cfoutput>"#encodeForJavaScript(application.blog.t('js.checkEmailTitle'))#"</cfoutput>;
						var successMessage = <cfoutput>"#encodeForJavaScript(application.blog.t('js.checkEmail'))#"</cfoutput>;
					}
				}

				// Raise the message.
				$.when(kendo.ui.ExtWaitDialog.show({ title: successTitle, message: successMessage, icon: "k-ext-information" }));
				// Use a quick set timeout in order for the data to load.
				setTimeout(function() {
					// Close the success message window.
					kendo.ui.ExtWaitDialog.hide();
					// Close the window
					closeAddCommentSubscribeWindow(windowName);
					postCommentSubscribeSending = false;
				}, 3000);
			}
		}//..function postCommentSubscribeResponse(response, uiInterface){
						  
		// Subscribe to the blog.  -------------------------------------------------------------------------------------
		// Invoked via the addCommentSubscribe.cfm window after Kendo validation occurs.
		function subscribeToBlog(sideBarType){
			if (sideBarType == 'div'){
				subscribeFormName = 'subscribeViaDiv';
			} else {
				subscribeFormName = 'subscribeViaPanel';
			}

			// Get the email address that was typed in.
			var email = $( "#" + subscribeFormName ).val();
			// alert(email);
			// Submit form via AJAX.
			$.ajax({
				type: 'post', 
				// This posts to the proxy controller as it needs to have session vars and performs client side operations.
				url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=subscribe",
				data: {
					email: email
				},//..data: {
				dataType: "json",
				cache: false,
				success: function(data) {
					setTimeout(function () {
						subscribeResponse(data);
					}, 500);//..setTimeout(function () {
				}//..success: function(data) {
			});//..$.ajax({

			// Open the please wait window. Note: the ExtWaitDialog's are based upon an open source project and not a part of the Kendo official library. I prefer this design over Kendo's dialog offerings. I have extended this library with some of my own designs.
			$.when(kendo.ui.ExtWaitDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('search.wait'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('js.pleaseWait'))#"</cfoutput>, icon: "k-ext-information" }));
			// Use a quick set timeout in order for the data to load.
			setTimeout(function() {
				// Close the wait window that was launched in the calling function.
				kendo.ui.ExtWaitDialog.hide();
			}, 500);
			// Return false in order to prevent any potential redirection.
			return false;
		}//..function subscribeToBlog(email){
						  
		function subscribeResponse(response){
			//alert('subscribeResponse ' + uiInterface);
			// Extract the data in the response.
			var message = response.message;
			// Display it.			  
			$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('subscribe.button'))#"</cfoutput>, message: message, icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
		}
	<cfif isDefined("URL.confirmSubscription") and isDefined("URL.token")>
		// Confirm blog subscription.  -------------------------------------------------------------------------------------	
		// Invoked via ta listener from this template.
		function confirmSubscription(token){
			// Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension.
			 $.when(kendo.ui.ExtYesNoDialog.show({ // Alert the user and ask them if they want to double opt in
				title: <cfoutput>"#encodeForJavaScript(application.blog.t('js.confirmSubscription'))#"</cfoutput>,
				message: <cfoutput>"#encodeForJavaScript(application.blog.t('js.subscribeTo', {blog: encodeForHTML(application.BlogDbObj.getBlogTitle())}))#"</cfoutput>,
				icon: "k-ext-information",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
				height: "215px"
			 })
			).done(function (response) { // If the user clicked 'yes', confirm.
				if (response['button'] == 'Yes'){// remember that js is case sensitive.
					
					// Get the token via the URL.
					var token = <cfoutput>'#encodeForJavaScript(URL.token ?: "")#'</cfoutput>;
					
					// Submit form via AJAX.
					$.ajax({
						type: 'post', 
						// This posts to the proxy controller as it needs to have session vars and performs client side operations.
						url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=confirmSubscriptionViaToken",
						data: {
							token: token
						},//..data: {
						dataType: "json",
						cache: false,
						success: function(data) {
							setTimeout(function () {
								confirmSubscriptionResponse(data);
							}, 500);//..setTimeout(function () {
						}//..success: function(data) {
					});//..$.ajax({

					// Open the please wait window. Note: the ExtWaitDialog's are based upon an open source project and not a part of the Kendo official library. I prefer this design over Kendo's dialog offerings. I have extended this library with some of my own designs.
					$.when(kendo.ui.ExtWaitDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('search.wait'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('js.pleaseWait'))#"</cfoutput>, icon: "k-ext-information" }));
					// Use a quick set timeout in order for the data to load.
					setTimeout(function() {
						// Close the wait window that was launched in the calling function.
						kendo.ui.ExtWaitDialog.hide();
					}, 500);
					// Return false in order to prevent any potential redirection.
					return false;
				}//...if (response['button'] == 'Yes')
			});

		}//..function confirmSubscription(token){
						  
		function confirmSubscriptionResponse(response){
			//alert('confirmSubscription ' + uiInterface);
			// Extract the data in the response.
			var message = <cfoutput>"#encodeForJavaScript(application.blog.t('js.thanksSubscribingBlog'))#"</cfoutput>;
			// Display it.			  
			$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('js.subscribed'))#"</cfoutput>, message: message, icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
		}

	</cfif><!---<cfif isDefined("URL.email") and isDefined("URL.token")>--->	
	<cfif isDefined("URL.email") and isDefined("URL.token")>
		// Unsubscribe to the blog.  -------------------------------------------------------------------------------------	
		// Invoked via ta listener from this template.
		function unsubscribe(){
		
			// Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension.
			 $.when(kendo.ui.ExtYesNoDialog.show({ // Alert the user and ask them if they want to unsubscribe
				title: <cfoutput>"#encodeForJavaScript(application.blog.t('js.unsubscribeSure'))#"</cfoutput>,
				message: <cfoutput>"#encodeForJavaScript(application.blog.t('js.noMoreEmail', {blog: encodeForHTML(application.BlogDbObj.getBlogTitle())}))#"</cfoutput>,
				icon: "k-ext-warning",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
				height: "215px"
			 })
			).done(function (response) { // If the user clicked 'yes', unsubscribe.
				if (response['button'] == 'Yes'){// remember that js is case sensitive.
					
					// Get the email address and token via the URL.
					var email = <cfoutput>'#encodeForJavaScript(URL.email ?: "")#'</cfoutput>;
					var token = <cfoutput>'#encodeForJavaScript(URL.token ?: "")#'</cfoutput>;
					<cfif isDefined("URL.commentId")>commentId: <cfoutput>#val(URL.commentId)#</cfoutput></cfif>;
					// alert(email);
					
					// Submit form via AJAX.
					$.ajax({
						type: 'post', 
						// This posts to the proxy controller as it needs to have session vars and performs client side operations.
						url: "<cfoutput>#application.apiUrl#</cfoutput>/Comments.cfc?method=unsubscribe",
						data: {
							email: email,
							token: token
						},//..data: {
						dataType: "json",
						cache: false,
						success: function(data) {
							setTimeout(function () {
								unsubscribeResponse(data);
							}, 500);//..setTimeout(function () {
						}//..success: function(data) {
					});//..$.ajax({

					// Open the please wait window. Note: the ExtWaitDialog's are based upon an open source project and not a part of the Kendo official library. I prefer this design over Kendo's dialog offerings. I have extended this library with some of my own designs.
					$.when(kendo.ui.ExtWaitDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('search.wait'))#"</cfoutput>, message: <cfoutput>"#encodeForJavaScript(application.blog.t('js.pleaseWait'))#"</cfoutput>, icon: "k-ext-information" }));
					// Use a quick set timeout in order for the data to load.
					setTimeout(function() {
						// Close the wait window that was launched in the calling function.
						kendo.ui.ExtWaitDialog.hide();
					}, 500);
					// Return false in order to prevent any potential redirection.
					return false;
				}//...if (response['button'] == 'Yes')
			});

		}//..function unsubscribe(email){
						  
		function unsubscribeResponse(response){
			//alert('unsubscribeResponse ' + uiInterface);
			// Extract the data in the response.
			var message = <cfoutput>"#encodeForJavaScript(application.blog.t('js.unsubscribed'))#"</cfoutput>;
			// Display it.			  
			$.when(kendo.ui.ExtAlertDialog.show({ title: <cfoutput>"#encodeForJavaScript(application.blog.t('js.unsubscribedTitle'))#"</cfoutput>, message: message, icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "215px"}));
		}
	</cfif><!---<cfif isDefined("URL.email") and isDefined("URL.token")>--->	
	
		// Sidebar -----------------------------------------------------------------------------------------------------
		
		// Function to open the side bar panel. We need to have the name of the div that is consuming this in order to adjust the top padding.
		function toggleSideBarPanel(layer){
			// Determine if we should open or close the sidebar.
			if (getSidebarPanelState() == 'open'){
				// On desktop, set visibility to hidden, otherwise there will be an animation on desktop devices that just looks wierd.
				if (!isMobile){
					$('#sidebarPanel').css("visibility", "hidden"); 
				}
				// Close the sidebar
				$("#sidebarPanel").kendoResponsivePanel("close");
				// Change the value of the hidden input field to keep track of the state.
				$('#sidebarPanelState').val("closed");
			} else { //if ($('#sidebarPanel').css('display') == 'none'){ 
				// Set the padding.
				setSidebarPadding(layer);
				// Open the sidebar
				$("#sidebarPanel").kendoResponsivePanel("open");
			}//if ($('#sidebarPanel').css('display') == 'none'){ 
		}
		
		function onSidebarOpen(){
			// Change the value of the hidden input field to keep track of the state. We need some lag time and need to wait half of a second in order to allow the form to be changed, otherwise, we can't keep an accurate state and the panel will always think that the panel is closed and always open when you click on the button.
			// Display the sidebar 
			$('#sidebarPanel').fadeTo(0, 500, function(){
				$('#sidebarPanel').css('visibility','visible'); 
				// Set the state
				$('#sidebarPanelState').val("open");
			}); // duration, opacity, callback
		}
		
		// Event handler for close event for mobile devices. Note: this is not consumed with desktop devices.
		function onSidebarClose(){
			// Hide the sideBar
			$('sidebarPanel').css("visibility", "hidden"); 
			$('#sidebarPanel').fadeTo(500, 0, function(){
				// Change the value of the hidden input field to keep track of the state.
				$('#sidebarPanelState').val("closed");
			}); // duration, opacity, callback
		};
		
		// Sidebar helper functions.
		function getSidebarPanelState(){
			// Note: There is no way to automatically get the state, so I am toggling a hidden form with the state using the onSideBarOpen and close. Also, when the user clicks on the button the first time, there will be an error 'Uncaught TypeError: Cannot read property 'style' of undefined', so we will put this in a try block and iniitialize the panel if there is an error. 
			
			// The hidden sidebarPanelState form is set to initial on page load. We need to initialize the sidebarPanel css by setting the css to display: 'block'
			if ($('#sidebarPanelState').val() == 'initial'){
				// Set the display property to block. 
				$('#sidebarPanel').css('display', 'block');
				var sidebarPanelState = 'closed';
			} else if (($('#sidebarPanelState').val() == 'open')){
				var sidebarPanelState = 'open';
			} else if (($('#sidebarPanelState').val() == 'closed')){
				var sidebarPanelState = 'closed';
			} else {
				// Default state is closed (if anything goes wrong)
				var sidebarPanelState = 'closed';
			}
			return sidebarPanelState;
		}
		
		function setSidebarPadding(layer){
			if (layer == 1){// The topMenu element is invoking this method.
				// Set the margin (its different between mobile and desktop).
				if (isMobile){
					// The header is 105px for mobile.
					var marginTop = "105px";
				} else {
					// The header is 110 for desktop.
					var marginTop = "110px";
				}
				var marginTop = marginTop;

				// Set the css margin-top property. We want this underneath the calling menu.
				$('#sidebarPanel').css('margin-top', marginTop);
			} else if (layer == 2){// The fixed 'fixedNavHeader' element is invoking this method.
				// The height of the fixedMenu is 35 or 45 pixels depening upon device.
				// Set the margin (its different between mobile and desktop).
				if (isMobile){
					// The fixedNavHeader is 35 pixels for mobile. We'll add another 2px.
					var marginTop = "37px";
				} else {
					// We need to find out how far from the top we are to figure out how many pixes to drop the Kendo responsive panel down as we have scrolled away from the top of the screen.
					var pixelsToTop = window.pageYOffset || document.documentElement.scrollTop;
					// Add pixels to top to the height of the fixed nav header. The fixedNavHeader is 45 pixels for desktop. We are going to add 2px.
					var marginTop = (pixelsToTop + 47) + "px";
				}
				var marginTop = marginTop;
				// Set the margin-top css property. We want this underneath the calling menu.
				$('#sidebarPanel').css('margin-top', marginTop);
			}
		}//..function setSidebarPadding(layer){
		
		//**************************************************************************************************************
		// Helper functions 
		//**************************************************************************************************************
		
		// Functions to create various links
		function makePostLink(isPage, datePosted, postAlias){
			if (isPage){
				return postAlias;
			} else {
				var dt = new Date(datePosted);
				var yyyy = dt.getFullYear();
				var m = dt.getMonth()+1;
				var d = dt.getDay()+1;
				return yyyy + "/" + m + "/" + d + "/" + postAlias;
			}
		}
		
		// The comment link is the post link with a ''#c' + commentId 
		function makeCommentLink(isPage, datePosted, postAlias, commentId){
			var postLink = makePostLink(isPage, datePosted, postAlias);
			var commentLink = postLink + "#c" + commentId;
			return commentLink;
		}

		// Used to scroll to a particular comment.
		function anchorScroll(fromObj, toObj, animateSpeed) {
			var fromOffset = fromObj.offset();
			var toOffset = toObj.offset();
			var offsetDiff = Math.abs(toObj.top - fromObj.top);

			var speed = (offsetDiff * animateSpeed) / 1000;
			// Below the menu bar that stays at the top (#fixedNavHeader), which used to cover the comment's first line (2026-12-21).
			var barHeight = $("#fixedNavHeader").outerHeight() || 0;
			$("html,body").animate({
				scrollTop: Math.max(toOffset.top - barHeight - 10, 0)
			}, animateSpeed);
		}//..function anchorScroll(fromObj, toObj, animateSpeed) {

		//**************************************************************************************************************
		// Widget UI settings 
		//**************************************************************************************************************

		// Document read block. Note: functions inside will not be available.
		$(document).ready(function() {
						  
			/* Kendo FX */
			/* To place an expading image into the blog content with an entry, use the following code in the entry editor:
			<div id="fxZoom">
				<img src="../../blog/doc/settings/adminUserLink.png" />
			</div>
			*/
			$("#fxZoom img").hover(function() {
				kendo.fx(this).zoom("in").startValue(.5).endValue(1).play();
			}, function() {
				kendo.fx(this).zoom("out").endValue(.5).startValue(1).play();
			});
			
		});//..document ready

	</script>
	<cfsilent>
	<!--- End windows --->
	
	<!--- Fancybox and Kendo Panel Bar custom scripts. The panel bar is a fancy widget for the table of contents. Fancy Box is used to place expanding thumnail images that take up very little space within the blog content. Use the following example and type this into the blog entry editor (in the admin section):
	<a class="glightbox" href="/blog/doc/addThis/2addNewTool.png" data-gallery="steps12" title="Add New Tool"><img src="/blog/doc/addThis/2addNewToolThumb.png" alt="" /></a>
	I may build this functionality in with a new editor.
	--->
	</cfsilent>
	<script type="<cfoutput>#scriptTypeString#</cfoutput>">
	
		$(document).ready(function() {
		
			// Create an accordian style panel for all table of contents. 
			// Append a gtoc id to *all* ul elements inside a mce-toc class
			try {
				// Create a loop counter
				var tocLoop = 0;
				// Loop through all classes with mce-toc
				$('.mce-toc').each(function(index,el){
					// Find the ul
					var selectedDiv = $(el).find('ul');
					// Append the ul with a gtoc + loopCounter
					selectedDiv =  selectedDiv.attr('id', 'gtoc' + tocLoop);

					// Create the panel bar
					$("#gtoc" + tocLoop).kendoPanelBar({
						expandMode: "single"
					});
					// Increment the loop
					tocLoop++;
				});
			} catch(err) {
  				error = "Error generating Kendo Panel for TOC";
			}
			
			// GLightbox is only loaded when the page has a gallery, carousel, or video link. See galaxieLoader in head.cfm.
			galaxieGlightboxRefresh();

		});//..document.ready

		// Creates the GLightbox viewer for every .glightbox element on the page. Call it again after new galleries are added to the page, such as an admin window opening.
		function galaxieGlightboxRefresh() {
			if (!$('.glightbox').length) { return; }
			galaxieLoader.glightbox(function() {
				if (window.galaxieGlightboxInstance) { window.galaxieGlightboxInstance.destroy(); }
				// Items that share a data-gallery value open together as one slideshow.
				window.galaxieGlightboxInstance = GLightbox({
					selector: '.glightbox',
					touchNavigation: true,
					loop: true,
					zoomable: true
				});
			});
		}
		
		// Script that will allow us to expand the post containers to allow the user to see the comments.
		function handleComments(control){
			<!--- Show or hide a post's comments (2026-10-22): one open or close per click. It used to add another pair of click
			listeners every time it was called, so after a few clicks one click opened and closed the list several times and
			Hide Comments seemed to stop working. The arrow passes itself in; window.event covers the older markup. --->
			var e = window.event;
			var span = control ? $(control) : $(e && (e.target || e.srcElement));
			if (!span.length || !span.attr("id")) { return; }
			var postId = span.attr("id").replace("commentControl", "");
			var content = $("#comment" + postId);
			var label = $("#commentControlLabel" + postId);
			if (span.hasClass("k-i-sort-desc-sm")) {
				label.text(window.galaxieT ? galaxieT("comments.hide") : "Hide Comments");
				span.removeClass("k-i-sort-desc-sm").addClass("k-i-sort-asc-sm");
				kendo.fx(content).expand("vertical").play();
			} else {
				label.text(window.galaxieT ? galaxieT("comments.show") : "Show Comments");
				span.removeClass("k-i-sort-asc-sm").addClass("k-i-sort-desc-sm");
				kendo.fx(content).expand("vertical").stop().reverse();
			}
		}
		
		<!--- A link to a comment (2026-10-22, owner), eg. .../my-post#c50 from a reply email, or #50: the comments are hidden until the
		arrow is clicked, so open that post's comments and scroll to the comment. On a post's own page showComment (above) opens them
		first but only finds #c50, not #50, so this waits for it and only opens the list if it is still closed. --->
		function openLinkedComment(){
			var match = /^#c?(\d+)$/.exec(window.location.hash || "");
			if (!match) { return; }
			var row = $("#c" + match[1]);
			if (!row.length) { return; }
			var list = row.closest("div[id^='comment']");
			var control = list.length ? $("#commentControl" + list.attr("id").replace("comment", "")) : $();
			if (control.length && control.hasClass("k-i-sort-desc-sm")) { handleComments(control[0]); }
			setTimeout(function() { row[0].scrollIntoView({ block: "center" }); }, 450);
		}
		$(function() { setTimeout(openLinkedComment, 800); });
		$(window).on("hashchange", openLinkedComment);
		
		/* Javascript utilities */
		// Helper function to determine if the numer is even or odd. This is used to create alternating row colors.
		function isOdd(num) {
			return num % 2;
		}
		
		// Dom utilities
		/* This function appends a value to a specified element in the DOM. Delimiter is optional and defaults to a comma */
		function appendValueToElement(value,elementId,delimiter){
			// Written by Gregory Alexander
			// The delimiter is optional and defaults to a comma
			if (delimiter == null){
				var delimiter = ",";
			}
			
			// Get the element
			el = $("#" + elementId);
			// Does the value contain anything?
			if (el.val().length > 0){
				// Append the new value to the existing form
				el.val(el.val() + delimiter + value);
			} else { 
				// Insert the value into the empty form
				el.val(value);
			}
		}
		
		// String utilities
		
		/* Gets text past ColdFusion's and Lucee's Global Script Protection (5.03). Script protection changes script, style and iframe tags,
		and on Adobe ColdFusion 2025 also img, form, svg and many more, onclick= and the like, javascript: and alert( into InvalidTag and
		similar strings. The text is sent as "galaxie64:" and base64 instead: the URL-safe alphabet without the = padding has none of the
		characters those patterns look for, so the server gets exactly what was typed. Udf.cfc unpackFromBrowser decodes it; StringUtils.cfc
		sanitizeStrForDb calls it first. This replaces the old approach that renamed '<script' to '<attachScript' and so on. */
		function bypassScriptProtection(s){
			return 'galaxie64:' + btoa(unescape(encodeURIComponent(s || ''))).replace(/=+$/, '').replace(/\+/g, '-').replace(/\//g, '_');
		}

		
		/* 
		Generic remove function using jQuery. This is the fastest and cleanest approach that I have found and I don't have to use regex. It will remove content between tags (<postData>), elements using an ID, and classes if you use a '.' to prefix the class name.
		Usage to remove our postData tag that indicates that LD+Json is being used: removeStr(value, "postData") 
		Usage to remove the 'foo' class from a string: removeStrBetween(str, '.foo');
		*/
		var removeStrBetween = function(str, selector) {
			// Create a new container to operate on
			var wrapped = $("<div>" + str + "</div>");
			// Remove the content between the tags.
			wrapped.find(selector).remove();
			// Return it
			return wrapped.html();
		}
		
		// Function to truncate and add an elipsis if the text exceeds a certain value
		function truncateWithEllipses(text, max) {
			return text.substr(0,max-1)+(text.length>max?'...':''); 
		}

		function stripHtml(html){
			html.replace(/<[^>]*>?/gm, '');
			return html;
		}
		
		// Determine if a string has a space 
		function hasWhiteSpace(s) {
			const whitespaceChars = [' ', '\t', '\n'];
			return whitespaceChars.some(char => s.includes(char));
		}
		
		// ColdFusion like string functions
		
		// ReplaceNoCase, scope is either 'all' or 'one'. 
		// Gregory Alexander <www.gregoryalexander.com>
		function replaceNoCase(string,subString,replacement, scope){
			if (scope == 'all'){
				// i is a RegEx ignore case flag, g is global flag
				var regEx = new RegExp(subString, "ig");
			} else {
				// i is an RegEx ignore case flag
				var regEx = new RegExp(subString, "i");
			}
			// i is an ignore case flag, g is global flag
			var regEx = new RegExp(subString, "ig");
			var result = string.replace(regEx, replacement);
			return result;
		}

		// ColdFusion like list functions

		function listLen(list, delimiter){
			// Gregory Alexander <www.gregoryalexander.com>
			if(delimiter == null) { delimiter = ','; }
			var thisLen = list.split(delimiter);
			return thisLen.length;
		}
		
		function listGetAt(list, position, delimiter, zeroIndex) {
			// Gregory Alexander <www.gregoryalexander.com>
			if(delimiter == null) { delimiter = ','; }
			if(zeroIndex == null) { zeroIndex = true; }
			list = list.split(delimiter);
			if(list.length > position) {
				if(zeroIndex){
					// Better handling for JavaScript arrays
					return list[position];
				} else {
					// Handles like the CF version without a zero-index
					return list[position-1];
				}
			} else {
				return 0;
			}
		}

		function listFind(list, value, delimiter) {
			// Adapted from a variety of sources by Gregory Alexander <www.gregoryalexander.com>
			var result = 0;
			if(delimiter == null) delimiter = ',';
			list = list.split(delimiter);
			for ( var i = 0; i < list.length; i++ ) {
				if ( value == list[i] ) {
					result = i + 1;
					return result;
				}
			}
			return result;
		}
		
		// Compares two lists of comma seperated strings. Used to determine if the selected capabilities match the default capabilities for a given role. Function based on the listCompare method found in cflib.
		function listCompare(string1, string2){
			// Adapted from a variety of sources by Gregory Alexander <www.gregoryalexander.com>
			var s = string1.split(",");
			for(var k = 0 ;k < s.length; k++){
				if(string2.indexOf("," + s[k] + ",") ){ 
				  return true;
				}
			}
			return false;
		}
		
		// Adds a value to a comma separated list. Will not add the value if the list already contains the value.
		function listAppend(list, value) {
		  // Adapted from a variety of sources by Gregory Alexander <www.gregoryalexander.com>
		  var re = new RegExp('(^|\\b)' + value + '(\\b|$)');
		  if (!re.test(list)) {
			return list + (list.length? ',' : '') + value;
		  }
		  return list;
		}
		
		// Removes a value to a comma separated list. Based on the ListDeleteValue function by Ben Nadel CF fuction https://gist.github.com/bennadel/9753040
		var listDeleteValue = function(list, value){
			// Adapted from a variety of sources by Gregory Alexander <www.gregoryalexander.com>
			var values = list.split(",");
			for(var i = 0 ; i < values.length ; i++) {
				if (values[i] == value) {
					values.splice(i, 1);
					return values.join(",");
				}
			}
			return list;
		}
		
		// URL functions
		
		// 
		// parseUri 1.2.2
		// (c) Steven Levithan <stevenlevithan.com>
		// MIT License
		/*
		Splits any well-formed URI into the following parts (all are optional):
		----------------------
		- source (since the exec method returns the entire match as key 0, we might as well use it)
		- protocol (i.e., scheme)
		- authority (includes both the domain and port)
		  - domain (i.e., host; can be an IP address)
		  - port
		- path (includes both the directory path and filename)
		  - directoryPath (supports directories with periods, and without a trailing backslash)
		  - fileName
		- query (does not include the leading question mark)
		- anchor (i.e., fragment) */

		function parseUri (str) {
			var	o   = parseUri.options,
				m   = o.parser[o.strictMode ? "strict" : "loose"].exec(str),
				uri = {},
				i   = 14;

			while (i--) uri[o.key[i]] = m[i] || "";

			uri[o.q.name] = {};
			uri[o.key[12]].replace(o.q.parser, function ($0, $1, $2) {
				if ($1) uri[o.q.name][$1] = $2;
			});

			return uri;
		};

		parseUri.options = {
			strictMode: false,
			key: ["source","protocol","authority","userInfo","user","password","host","port","relative","path","directory","file","query","anchor"],
			q:   {
				name:   "queryKey",
				parser: /(?:^|&)([^&=]*)=?([^&]*)/g
			},
			parser: {
				strict: /^(?:([^:\/?#]+):)?(?:\/\/((?:(([^:@]*)(?::([^:@]*))?)?@)?([^:\/?#]*)(?::(\d*))?))?((((?:[^?#\/]*\/)*)([^?#]*))(?:\?([^#]*))?(?:#(.*))?)/,
				loose:  /^(?:(?![^:@]+:[^:@\/]*@)([^:\/?#.]+):)?(?:\/\/)?((?:(([^:@]*)(?::([^:@]*))?)?@)?([^:\/?#]*)(?::(\d*))?)(((\/(?:[^?#](?![^?#\/]*\.[^?#\/.]+(?:[?#]|$)))*\/?)?([^?#\/]*))(?:\?([^#]*))?(?:#(.*))?)/
			}
		};
		
	</script>

<cfif application.Udf.isLoggedIn()>
	<!--- Sign back in where you are (5.0.x, 2026-10-31, owner). Only on pages drawn for someone signed in. When the session ends
	(a 403, or "Invalid token" because the page's security token belonged to the old session), the small sign-in window opens
	over the page instead of a request failing quietly. After signing in, the new session's token is fetched
	(ProxyController getAdminCsrfToken) and swapped into every later request in place of the page's old one - the page has it
	written into dozens of addresses and forms - and admin windows that came up empty are loaded again. The action that failed
	is not repeated on its own: the person does it again. --->
	<script>
		// Whether an answer (text, or json already parsed) says the page's security token belonged to an ended session (2026-11-01).
		// Adobe ColdFusion can send json serialized twice, a json string holding the json. Also used by the admin home's Refresh Site
		// and Reload ORM Objects, so they leave it to the sign-in window instead of showing a failure.
		window.galaxieIsInvalidToken = function (answer) {
			var i, key;
			for (i = 0; i < 2 && typeof answer === "string"; i++) {
				try { answer = JSON.parse(answer); } catch (e) { return false; }
			}
			if (answer === "Invalid token") { return true; }
			if (!answer || typeof answer !== "object") { return false; }
			for (key in answer) {
				if (/^(errormessage|message)$/i.test(key) && /(^|>)Invalid token(<|$)/.test(String(answer[key]))) { return true; }
			}
			return false;
		};
		(function () {
			var pageTokens =["<cfoutput>#csrfGenerateToken('admin', false)#</cfoutput>"];
			var currentToken = pageTokens[0];
			var emptyWindows = [];
			function expired(xhr) {
				if (!xhr) { return false; }
				if (xhr.status === 403) { return true; }
				var text = $.trim(xhr.responseText || "");
				if (text === "Invalid token" || text === '"Invalid token"' || /<string>Invalid token<\/string>/.test(text)) { return true; }
				// Some answers are json, such as Refresh Site's { "success": false, "errorMessage": "Invalid token" } (2026-11-01).
				return window.galaxieIsInvalidToken(text);
			}
			$(document).ajaxComplete(function (e, xhr, settings) {
				var url = (settings && settings.url) || "";
				if (!expired(xhr) || /method=(ajaxLogin|getAdminCsrfToken)/.test(url)) { return; }
				if (/adminInterface\.cfm/.test(url)) { emptyWindows.push(url); }
				if (!$("#loginWindow").length) { createLoginWindow(); }
			});
			// Every request after signing in again carries the new token instead of the page's old one.
			$.ajaxPrefilter(function (options) {
				$.each(pageTokens, function (i, oldToken) {
					if (!oldToken || oldToken === currentToken) { return; }
					if (typeof options.url === "string") { options.url = options.url.split(oldToken).join(currentToken); }
					if (typeof options.data === "string") { options.data = options.data.split(oldToken).join(currentToken); }
				});
			});
			// Called by the sign-in window (admin/adminInterface/ajaxLogin.cfm) once the password is accepted.
			window.galaxieSignedBackIn = function () {
				jQuery.ajax({ type: "post", url: "<cfoutput>#application.baseUrl#</cfoutput>/api/SignIn.cfc?method=getAdminCsrfToken", dataType: "json" })
					.done(function (r) {
						if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) { r = null; } }
						if (r && r.token) {
							if (pageTokens.indexOf(currentToken) < 0) { pageTokens.push(currentToken); }
							currentToken = r.token;
						}
						// Admin windows that opened empty while signed out: load them again.
						$(".k-window-content").each(function () {
							var w = $(this).data("kendoWindow"), content = w && w.options.content;
							var url = content && (content.url || content);
							if (w && typeof url === "string" && emptyWindows.indexOf(url) >= 0) { w.refresh(); }
						});
						emptyWindows = [];
						$.when(kendo.ui.ExtAlertDialog.show({ title: "Signed in again", message: "You're signed in again. Please do your last step once more: it didn't go through while you were signed out.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }));
					});
			};
		})();
	</script>
</cfif>
