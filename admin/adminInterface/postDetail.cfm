	<!--- Instantiate the Render.cfc. This will be used to render our directives and create video and map thumbnails --->
	<cfscript>
		RendererObj = createObject("component", application.rendererComponentPath);
		// Get the post ( ( getPostByPostId(postId, showPendingPosts, showRemovedPosts) ) )
		// cfset getPost = application.blog.posts.getPostByPostId(URL.optArgs,true,true)
		cfinvoke(component=application.blog.posts, method="getPostByPostId", returnvariable="getPost") {
			cfinvokeargument(name="postId", value=URL.optArgs);
			cfinvokeargument(name="showPages", value="true");
			cfinvokeargument(name="showBlogPosts", value="true");
			cfinvokeargument(name="showPendingPosts", value="true");
			cfinvokeargument(name="showRemovedPosts", value="true");
		}
		// Autosave (2026-11-18, owner; models/PostAutosave.cfc): this person's crash copy of the post, if one was left behind. The
		// browser keeps its own copy too; the script at the end of this file offers the newer of the two when it differs from the post.
		postAutosaveUserId = val(application.blog.users.getUserIdByUserName(session.userName));
		try {
			postAutosave = application.blog.getPostAutosave().get(val(getPost[1]['PostId']), postAutosaveUserId);
		} catch (any cfcatch) {
			postAutosave = {};
		}
		// Revision history (2026-11-18, PostRevisions.cfc): how many copies are kept, for the link under the editor.
		postRevisionCount = application.blog.getPostRevisions().count(val(getPost[1]['PostId']));
		// Base64, so nothing in the text (a </script>, quotes) can break the page it is written into. An autosave that can't be read never
		// stops the post from opening (2026-11-19): it's left out, and what came back is logged.
		postAutosaveB64 = "";
		try {
			if (isStruct(postAutosave) and structKeyExists(postAutosave, "body")) {
				postAutosaveB64 = toBase64(charsetDecode(serializeJSON({ "title": postAutosave.title ?: "", "description": postAutosave.description ?: "", "body": postAutosave.body ?: "", "clientStamp": postAutosave.clientStamp ?: 0 }), "utf-8"));
			}
		} catch (any cfcatch) {
			cflog(file="galaxieBlogErrors", type="warning", text=(request.galaxieLogSite ?: "") & "Edit Post #getPost[1]['PostId']#: the autosave was left out (#cfcatch.message#); it had: #isStruct(postAutosave) ? structKeyList(postAutosave) : 'not a struct'#");
			postAutosaveB64 = "";
		}
		// Is this post an event? Event is a Post Type beside Blog Post and Page (2026-10-16): an event is a blog post with event
		// details (admin/adminInterface/eventDetail.cfm, window 99). The type radios below show it, with a summary and Event details.
		postEvent = arrayLen(getPost) ? application.events.getEvent(getPost[1]['PostId']) : {};
		postIsEvent = not structIsEmpty(postEvent);
		postEventWhen = postIsEvent ? application.events.shortWhenText(postEvent, application.blog.getAdminLanguage()) : "";
		// Is this page a booking page? Booking is a Post Type beside Page (2026-10-17): a page whose text is followed by the booking
		// form (admin/adminInterface/bookingPageDetail.cfm, window 104; models/Bookings.cfc, Booking pages).
		postBookingOffer = arrayLen(getPost) and getPost[1]['IsPage'] ? application.bookings.getPageOffer(getPost[1]['PostId']) : "";
		postIsBooking = len(postBookingOffer) gt 0;
		postBookingLabel = postIsBooking ? application.bookings.offerLabel(postBookingOffer) : "";
		// Is this page a shop page? Shop is a Post Type beside Booking (2026-10-21): a page whose text is followed by products
		// (admin/adminInterface/shopPageDetail.cfm, window 116; models/Shop.cfc, Shop pages).
		postShopOffer = arrayLen(getPost) and getPost[1]['IsPage'] ? application.shop.getPageOffer(getPost[1]['PostId']) : "";
		postIsShop = len(postShopOffer) gt 0;
		postShopLabel = postIsShop ? application.shop.offerLabel(postShopOffer) : "";
		// cfdump var="#getPost#"
		// Get the Body
		body = getPost[1]["Body"];
		// And more body (when a <more/> tag is present)
		moreBody = getPost[1]["MoreBody"];
		// Set the body. We need to determine the content based upon the more tag if it exists. If the more tag exists- append the moreBody to the body
		if (len(moreBody)) {
			// Append the more body to the body. TinyMce will append an extra more tag, we might as well do it here.
			body = body & '<more/> ' & moreBody;
		}
		// If there are scripts, put HTML comments around them to escape the sript- otherwise the content will terminate at the fist script when using the tinymce setContent method.
		body = RendererObj.renderScriptsToTinyMce(body);
		// Also render the post for prism. We need to add pre and script tags here.
		body = RendererObj.renderCodeForPrism(body);
		// Compare the datePosted and blogSortDate to set the initial value of the blogSortDateChange hidden field. We only want to set this to 1 (true) if the two dates are different
		// Debugging
		// cfoutput
		// 	getPost[1]['DatePosted']: #getPost[1]['DatePosted']#<br/>
		// 	getPost[1]['BlogSortDate']: #getPost[1]['BlogSortDate']#<br/>
		// 	blogSortDateIsDifferent: #blogSortDateIsDifferent#<br/>
		// 	dateCompare(getPost[1]['DatePosted'], getPost[1]['BlogSortDate']): #dateCompare(getPost[1]['DatePosted'], getPost[1]['BlogSortDate'])#<br/>
		// cfoutput
		if (dateCompare(getPost[1]['DatePosted'], getPost[1]['BlogSortDate']) eq 0) {
			blogSortDateIsDifferent = 0;
		} else {
			blogSortDateIsDifferent = 1;
		}
		// Subscriber email (2026-10-12). Whether to email is now decided when Submit is clicked (verifyPostEmail below), not
		// when this window opens: the old check compared the post's date with the time the window was opened, so a post whose
		// date was still a little ahead at that moment never offered to email, however long the window then stayed open.
		// - releasedPostEmailMode: Blog Options, Subscriber Email - 'prompt' (ask) or 'auto' (send the first time it is released).
		// - a post whose date is still ahead when Submit is clicked is scheduled: savePost creates the task that releases and emails
		//   it when it goes live, so the editor only says so.
		// - blogNowAtLoad: the blog's own clock (blogNow) when this window opened. The script adds the time the window has been
		//   open, so the comparison uses the blog's time zone, not the time zone of the computer the editor runs on.
		releasedPostEmailMode = application.blog.getReleasedPostEmailMode();
		// A translation is never emailed (5.35, Translations.cfc sendsSubscriberEmail), so Submit doesn't ask about it either.
		postIsTranslation = false;
		try {
			postIsTranslation = application.blog.hasExtraLanguages() and not application.blog.getTranslations().sendsSubscriberEmail(val(getPost[1]['PostId']));
		} catch (any translationError) {}
		// A test site (Is Production unchecked in Blog Settings) offers a test copy to the blog's own address instead, when it has one,
		// and never says that subscribers are emailed (2026-12-23, owner).
		blogIsProduction = application.blog.isProductionSite();
		testEmailPossible = isValid("email", application.BlogDbObj.getBlogEmail() ?: "");
		scheduledEmailText = blogIsProduction ? "your subscribers will be emailed then" : (testEmailPossible ? "since this is a test site, only the blog's own address gets a test email then, not your subscribers" : "since this is a test site, your subscribers won't be emailed");
		postWasMailed = isBoolean(getPost[1]["Mailed"]) and getPost[1]["Mailed"];
		blogNowAtLoad = application.blog.blogNow();
		// Was this already mailed?
		if (getPost[1]["Mailed"]) {
			// The user can still email the post again
			promptEmailTitle = "Do you want to email the post again?";
			promptEmailMessage = "A previous email was sent, do you want to send the revised post out again?";
		} else {
			promptEmailTitle = "Do you want to email the post?";
			promptEmailMessage = "Do you want to send this post out to your subscribers?";
		}
		// When a post is being removed, we will warn the user that the post will be removed. If the user accepts, we will prompt the user again to ask them if they want to redirect the URL.
		postRemoved = getPost[1]['Remove'];
		// What this user may do here (2026-12-16, services/Users.cfc): an Author can't delete a post for good, and scripts need Manage Settings.
		postRights = application.blog.users.sessionPostRights();
		postRedirectUrl = getPost[1]['RedirectUrl'];
		postRedirectType = getPost[1]['RedirectType'];
		if (postRemoved) {
			if (len(postRedirectUrl)) {
				postRemovedHtml = '<blockquote class="k-notification-warning"><p>This post has been removed and there is a <a href="javascript:promptForUrlRedirect()">#postRedirectType# URL redirect</a> in place.</p>#postRights.ownOnly ? "" : '<p>You may permanently <a href="javascript:deletePost();">delete it</a>, however, doing so will delete the redirect as well.</p>'#</blockquote>';
			} else {
				postRemovedHtml = '<blockquote class="k-notification-warning"><p>This post has been removed.#postRights.ownOnly ? "" : ' You may permanently <a href="javascript:deletePost();">delete it</a>.'#</p></blockquote>';
			}
		}
	</cfscript>
	
	<!--- (11-06) A hero preview was rendered here and never used (heroCoverBlock.cfm draws the hero). It also used up the moving
	gradient's styles, which Renderer.cfc writes once per request, so the real preview below lost its gradient. --->
		
	<cfif not arrayLen(getPost)>
		<p>Post does not exist</p>
		<cfabort>
	</cfif>
	
	<!--- Drop down queries --->
	<!--- Get all of the selected categories. We need this to display the current categories in the dropdown menu --->
	<cfscript>
		getSelectedCategories = application.blog.categories.getCategoriesForPost(URL.optArgs);
		getSelectedTags = application.blog.tags.getTagsForPost(URL.optArgs);
		getRelatedPosts = application.blog.posts.getRelatedPosts(postId=URL.optArgs);
		// Related Posts: cfdump var="#getRelatedPosts#"
		// Page Collections - which Collection(s) this Page belongs to, plus every Collection that exists to populate the multi-select. Only relevant for a Page, not a Post.
		getSelectedPageCollections = application.blog.pageCollections.getPageCollectionsForPost(URL.optArgs);
		getAllPageCollectionsForDropdown = application.blog.pageCollections.getAllPageCollections();
		// Create a list of categories
		thisSelectedCategoryIdList = "";
		// Loop through the selected categories (note: listAppend can be used here too. I am used to this approach)
		cfloop(from="1", to=arrayLen(getSelectedCategories), index="i") {
			if (i eq 1) {
				thisSelectedCategoryIdList = getSelectedCategories[i]['CategoryId'];
			} else {
				thisSelectedCategoryIdList = thisSelectedCategoryIdList & ',' & getSelectedCategories[i]['CategoryId'];
			}
		}
	</cfscript>

	<style>
		label {
			font-weight: normal;
		}

		normalFontWeight {
			font-weight: normal;
		}
	</style>

	<!---//***************************************************************************************************************
				TinyMce Scripts
	//****************************************************************************************************************--->
		
	<!---********************* Post Detail editor *********************--->
	<!--- Set the common vars for tinymce. --->
	<cfsilent>
	<cfscript>
		selectorId = "postEditor";
		if (smallScreen) {
			editorHeight = "600";
		} else {
			editorHeight = "650";
		}
		// This string is used by the tiny mce editor to handle image uploads
		imageHandlerUrl = application.baseUrl & "/api/Media.cfc?method=uploadImage&mediaProcessType=post&mediaType=image&postId=" & getPost[1]['PostId'] & "&selectorId=" & selectorId & "&csrfToken=" & csrfToken;
		contentVar = body;
		// EncodeForHTMLAttribute
		imageMediaIdField = "imageMediaId";
		imageClass = "entryImage";
		if (smallScreen) {
			toolbarString = "undo redo | bold italic | link | image media fancyBoxGallery";
		} else {
			toolbarString = "insertfile undo redo | styleselect | bold italic | alignleft aligncenter alignright alignjustify | bullist numlist outdent indent | link | image editimage fancyBoxGallery insertScene | media | map mapRouting | webForm booking product documents customWindow | hr emoticons";
		}
		includeGallery = true;
		includeCustomWindow = true;
		// Forms (2026-10-13): the Insert Form button.
		includeWebForm = true;
		// Booking (2026-10-17): only on pages. A blog post can't hold a booking - a booking stays available, so it belongs on a page.
		// Not on a booking page either (2026-10-17): it adds its own booking form under the text (Booking details sets what it offers).
		includeBooking = arrayLen(getPost) and getPost[1]['IsPage'] and not postIsBooking;
		// The shop (2026-10-21): a product card goes in a post or a page.
		includeProduct = true;
		// Documents (2026-12-17): the list of documents a reader may open goes in a post or a page.
		includeDocuments = true;
	</cfscript>
	</cfsilent>
	<!--- Include the tinymce js template --->
	<cfinclude template="#application.baseUrl#/includes/templates/js/tinyMce.cfm">
		
	<cfsilent>
	
	<!---//***************************************************************************************************************
				Kendo Scripts
	//****************************************************************************************************************--->
	</cfsilent>
	
	<script>
		<!--- Plugins' sections in this window (postEditor.cfm, 2026-12-13) add a function here that saves their part before the post is
		saved: function (postId) { return a jQuery promise }. Started again each time the window opens. --->
		window.galaxiePostEditorBeforeSave = [];
		
		<!--- Raise a dialog when the post has been released and the title has changed. Chaning the title can be detrimental to SEO once the post is released, however, there are times when the user may want to change it. --->
		function checkTitle(){
			<!--- Set a var to determine if the post has been released. We also want to check the dates when the post is first released, but not afterward --->
			var postReleased = <cfif getPost[1]["Released"]>true<cfelse>false</cfif>;
			
			if ( postReleased && ( $("#title").val() != $("#title").prop("defaultValue") ) ) {
				<!--- If the title has changed, raise an alert --->
				$.when(kendo.ui.ExtYesNoDialog.show({ 
						title: "Change Title and Link?",
						message: "Changing the post link after the post has been released can have adverse effects on SEO especially if Goolgle indexed the URL. Do you also want to change the link to your post?",
					icon: "k-ext-info",
					width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
					height: "275px"
					})
				).done(function (response) { // If the user clicked 'yes'
					if (response['button'] == 'Yes'){// remember that js is case sensitive.
						<!--- Change the hidden form to indicate that we will change the title and link --->
						$("#changeTitleAndLink").val(1);
					} else {
						<!--- We are changing the title, but not the link --->
						$("#changeTitleAndLink").val(0);
					}
				});//).done(function (response)...
			}
		}

		$(document).ready(function() {

			<!--- The window's title/height/width are set generically by createAdminInterfaceWindow() before this content even loads (it doesn't know yet whether postId is a Page or a Post), so this is the one place that actually knows - update the title here instead. --->
			<cfif getPost[1]['IsPage']>
			try {
				$("#postDetailWindow").data("kendoWindow").title("Edit Page");
			} catch (e) {
				<!--- Do nothing --->
			}
			</cfif>

			<!--- Set a var to determine if the post has been released. We also want to check the dates when the post is first released, but not afterward --->
			var postReleased = <cfif getPost[1]["Released"]>true<cfelse>false</cfif>;
			var todaysDate = new Date(); 
			<!--- Are the post dates and sort dates the same? If so, we are assuming that the two dates are identical when suggesting a date change. If they are different dates, we will leave the sort date alone when suggesting dates. --->
			var originalPostDate = <cfoutput>#application.Udf.jsDateFormat(getPost[1]['DatePosted'])#</cfoutput>;
			var originalBlogSortDate = <cfoutput>#application.Udf.jsDateFormat(getPost[1]['BlogSortDate'])#</cfoutput>;
			
			<!--- Compare the post date to the sort date and set a var --->
			if (originalPostDate.getTime() === originalBlogSortDate.getTime() ){
				var syncPostAndSortDate = true;
			} else {
				var syncPostAndSortDate = false;
			}
			
			<!--- Check and recommend dates when the date is changed or the post has just been released. --->
			function checkAndRecommendDates(selectedDate, fromReleased) {
				<!--- Check to see if the selected date is greater than today --->
				if (selectedDate > todaysDate){
					<!--- A date ahead schedules the post: it stays unreleased, and a task releases it (and emails the subscribers) at
					that time. The buttons say what each choice does (2026-11-18, owner): before, "No" quietly changed the date to now,
					so the post went out at once on Submit. From the Released checkbox: keep it scheduled (Released is unchecked
					again, as a scheduled post is) or release it now (the date becomes now). From the date: schedule it, or use now. --->
					var when = kendo.toString(selectedDate, "dddd, MMM d 'at' h:mm tt");
					var keepLabel = fromReleased ? "Keep scheduled" : "Schedule it";
					var nowLabel = fromReleased ? "Release now" : "Use the current date";
					var datesDeferred = new $.Deferred();
					function closeDatesDialog(button) { $("#extYesNoDialog").data("kendoExtDialog").close(); datesDeferred.resolve({ button: button }); }
					kendo.ui.ExtYesNoDialog.show({
						title: fromReleased ? "This post is scheduled" : "Schedule this post?",
						message: fromReleased
							? "It's set to go out on its own on " + when + ", and <cfoutput>#scheduledEmailText#</cfoutput>. Keep it scheduled, or release it now? Release now changes its date to now, and it goes out when you press Submit."
							: "With this date, the post goes out on its own on " + when + ", and <cfoutput>#scheduledEmailText#</cfoutput>. It's scheduled when you press Submit.",
						icon: "k-ext-info",
						width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
						height: "260px",
						buttons: [{ name: keepLabel, click: function () { closeDatesDialog("keep"); } }, { name: nowLabel, click: function () { closeDatesDialog("now"); } }]
					});
					<!--- The dialog's buttons are 100px wide, too narrow for these labels. --->
					$("#extYesNoDialog").parent().find(".k-ext-dialog-buttons .k-button").css({ width: "auto", padding: "4px 14px" });
					datesDeferred.done(function (response) {
						if (response.button == "now"){
							<!--- Change the date to now --->
							$("#datePosted").data("kendoDateTimePicker").value(new Date());
						} else if (fromReleased) {
							<!--- Keep it scheduled: a scheduled post isn't released until its time comes. --->
							$("#released").prop("checked", false);
						}
					});
				<!--- Is the selected date less than today's date? --->
				} else if (selectedDate < todaysDate){
					<!--- Suggest changing the post date --->
					$.when(kendo.ui.ExtYesNoDialog.show({ 
						title: "Can we change the post date to the current time and date?",
						message: "You are using an older date and this may negatively impact the post placement and your RSS feeds. Can we change the post date using the current date?",
						icon: "k-ext-info",
						width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
						height: "275px"
						})
					).done(function (response) { // If the user clicked 'yes'
						if (response['button'] == 'Yes'){// remember that js is case sensitive.
							<!--- Change the date posted to now --->
							$("#datePosted").kendoDateTimePicker({
								value: new Date(Date.now())
							});
							<!--- Change the sort date in the hidden field when they are the same --->
							$("#newBlogSortDate").val( todaysDate );
						} else {
							<!--- Do nothing --->
						}
					});//).done(function (response)..
				}//} else if (this.value() < todaysDate){{..
            }//..onDatePostedChange
			
			<!--- Kendo Dropdowns Date posted date/time picker - Pages have no Date Posted field (no #datePosted element in the DOM to match, it's hidden below), so this whole init/change setup is Post-only. --->
			<cfif not getPost[1]['IsPage']>
			$("#datePosted").kendoDateTimePicker({
                componentType: "modern",
				value: <cfif len(getPost[1]['DatePosted'])>originalPostDate<cfelse>new Date()</cfif>,
				change: onDatePostedChange
            });

			<!--- Check the dates when the post date is changed. --->
			function onDatePostedChange() {
                <!--- Check and recommend dates depending upon the selected date --->
				checkAndRecommendDates(this.value());
            }//..onDatePostedChange
			</cfif><!---<cfif not getPost[1]['IsPage']>--->

			<!--- Also check the dates when the released button is clicked - guarded since a Page has the Released checkbox but no #datePosted widget to read. --->
			$('#released').click(function(){
				if($(this).is(':checked') && $("#datePosted").data("kendoDateTimePicker")){
					var selectedDate = $("#datePosted").data("kendoDateTimePicker").value();
					checkAndRecommendDates(selectedDate, true);
				}
			});
			
			<!--- --- author dropdown. --- --->
			<!--- Pages have no author field, and no #author select in the DOM to match (its HTML is hidden below) - same reasoning as the Tags/Related Posts blocks. --->
			<cfif not getPost[1]['IsPage']>
			var authorDs = new kendo.data.DataSource({
				transport: {
					read: {
						cache: false,
						<!--- Note: since this template is in a different directory, we can't specify the cfc template without the full path name. --->
						url: function() { // The cfc component which processes the query and returns a json string.
							return "<cfoutput>#application.baseUrl#</cfoutput>/api/Users.cfc?method=getAuthorsForDropdown&csrfToken=<cfoutput>#csrfToken#</cfoutput>";
						},
						dataType: "json",
						contentType: "application/json; charset=utf-8", // Note: when posting json via the request body to a coldfusion page, we must use this content type or we will get a 'IllegalArgumentException' on the ColdFusion processing page.
						type: "GET" //Note: for large payloads coming from the server, use the get method. The post method may fail as it is less efficient.
					}
				} //...transport:
			});//...var authorDs...

			<!--- Create the top level dropdown --->
			var author = $("#author").kendoDropDownList({
				<!--- cascadeFrom: "agencyRateCompanyCode", --->
				optionLabel: "Select...",
				<!--- Template to add a new type when no data was found. --->
				noDataTemplate: $("#addUser").html(),
				autoBind: false,
				dataTextField: "FullName",
				dataValueField: "UserId",
				filter: "contains",
				dataSource: authorDs,
				<!--- Use the close event to fire off events. The change event is fired off when setting the value of this dropdown list. --->
				close: onAuthorChange
			}).data("kendoDropDownList");

			<!--- Set default value by the value (this is used when the container is populated via the datasource). --->
			var author = $("#author").data("kendoDropDownList");
			author.value( <cfoutput>#getPost[1]['UserId']#</cfoutput> );
			author.trigger("change");

			<!--- On change function to save the selected value. --->
			function onAuthorChange(e){
				<!--- Get the value --->
				userId = this.value();
			}//...function onAuthorChange(e)
			</cfif><!---<cfif not getPost[1]['IsPage']>--->
			
			<!--- --- category dropdown. --- --->
			<!--- Pages only ever use Page Collections for grouping, not Categories (deliberately not both, to avoid reintroducing the tangled category-based membership the Page Collections redesign replaced) - no #postCategories select in the DOM for a Page (hidden below), so this whole block is Post-only. --->
			<cfif not getPost[1]['IsPage']>
			<!--- Category datasource. --->
			var categoryDs = new kendo.data.DataSource({
				<!--- serverFiltering: "true",// Since we are using serverFiltering, the values from the previous dropdown will be sent to the server for processing. --->
				transport: {
					read: {
						<!--- We are using a function to pass additional selected arguments to the cfc. --->
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getCategoriesForDropdown&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
						dataType: "json",
						contentType: "application/json; charset=utf-8", // Note: when posting json via the request body to a coldfusion page, we must use this content type or we will get a 'IllegalArgumentException' on the ColdFusion processing page.
						type: "GET" //Note: for large payloads coming from the server, use the get method. The post method may fail as it is less efficient.
					},//...read:
				}//...transport:
			});//...var categoryDs...

			<!--- Note: categories is a reserved Kendo word- if you name this categories, it will fail. --->
			$("#postCategories").kendoMultiSelect({
				autoBind: true,
				filter: "contains",
				<!--- Template to add a new type when no data was found. --->
				noDataTemplate: $("#addCategoryNoData").html(),
				placeholder: "Select Category...",
				dataTextField: "Category",
				dataValueField: "CategoryId",
				dataSource: categoryDs,
				value: [<cfloop from="1" to="#arrayLen(getSelectedCategories)#" index="i">
					<cfsilent>
					<cfscript>
						categoryId = getSelectedCategories[i]['CategoryId'];
						category = getSelectedCategories[i]['Category'];
					</cfscript>
					</cfsilent>
                    { CategoryId: "<cfoutput>#categoryId#</cfoutput>", Category: "<cfoutput>#category#</cfoutput>" },
                </cfloop>],
				change: function(e){
					<!--- Get the value --->
					var selectedCategories = $("#postCategories").data("kendoMultiSelect").value();
					<!--- And set it into the hidden form --->
					$("#selectedPostCategories").val(selectedCategories);
				}
			});//...$("#postCategories")
			</cfif><!---<cfif not getPost[1]['IsPage']>--->
			
			<!--- --- tags dropdown. --- --->
			<!--- Pages have no tags, and no #postTags select in the DOM to match (its HTML is hidden below) - skip this entire block for a Page, or kendoMultiSelect() ends up binding to a jQuery selection that matches nothing, which throws downstream. --->
			<cfif not getPost[1]['IsPage']>
			<!--- tag datasource. --->
			var tagDs = new kendo.data.DataSource({
				<!--- serverFiltering: "true",// Since we are using serverFiltering, the values from the previous dropdown will be sent to the server for processing. --->
				transport: {
					read: {
						<!--- We are using a function to pass additional selected arguments to the cfc. --->
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getTagsForDropdown&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
						dataType: "json",
						contentType: "application/json; charset=utf-8", // Note: when posting json via the request body to a coldfusion page, we must use this content type or we will get a 'IllegalArgumentException' on the ColdFusion processing page.
						type: "GET" //Note: for large payloads coming from the server, use the get method. The post method may fail as it is less efficient.
					},//...read:
				}//...transport:
			});//...var tagDs...

			<!--- Note: categories is a reserved Kendo word- if you name this categories, it will fail. --->
			$("#postTags").kendoMultiSelect({
				autoBind: true,
				filter: "contains",
				<!--- Template to add a new type when no data was found. --->
				noDataTemplate: $("#addTagNoData").html(),
				placeholder: "Select Tag...",
				dataTextField: "Tag",
				dataValueField: "TagId",
				dataSource: tagDs,
				value: [<cfloop from="1" to="#arrayLen(getSelectedTags)#" index="i">
					<cfsilent>
					<cfscript>
						tagId = getSelectedTags[i]['TagId'];
						tag = getSelectedTags[i]['Tag'];
					</cfscript>
					</cfsilent>
                    { TagId: "<cfoutput>#tagId#</cfoutput>", Tag: "<cfoutput>#tag#</cfoutput>" },
                </cfloop>]
			});//...$("#postTags")
			</cfif><!---<cfif not getPost[1]['IsPage']>--->

			<!--- Which Page Collection(s) this Page belongs to - reads its options straight from the server-rendered <option> list rather than a separate datasource, since Page Collections is a short, blog-wide list already rendered into the page. Pages only, so this element may not exist on a Post. noDataTemplate offers a way to create one on the spot when none exist yet, same pattern as the Category/Tag "not found, add it?" templates above. --->
			<cfif getPost[1]['IsPage']>
			$("#postPageCollections").kendoMultiSelect({
				autoBind: true,
				filter: "contains",
				noDataTemplate: $("#addPageCollectionNoData").html(),
				placeholder: "Select Page Collection...",
				value: [<cfloop array="#getSelectedPageCollections#" index="pcSel">
					<cfoutput>"#pcSel.pageCollectionId#",</cfoutput>
				</cfloop>]
			});//...$("#postPageCollections")
			</cfif>

			<!--- --- related posts dropdown. --- --->
			<!--- Pages have no related-posts concept, and no #relatedPosts select in the DOM (its HTML is hidden below) - same reasoning as the Tags block above. --->
			<cfif not getPost[1]['IsPage']>
			<!--- Related Posts datasource. --->
			var relatedPostsDs = new kendo.data.DataSource({
				transport: {
					read: {
						<!--- We are using a function to pass additional selected arguments to the cfc. --->
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=getPostsTitleAndId&csrfToken=<cfoutput>#csrfToken#</cfoutput>",
						dataType: "json",
						contentType: "application/json; charset=utf-8", // Note: when posting json via the request body to a coldfusion page, we must use this content type or we will get a 'IllegalArgumentException' on the ColdFusion processing page.
						type: "GET" //Note: for large payloads coming from the server, use the get method. The post method may fail as it is less efficient.
					},//...read:
				}//...transport:
			});//...var categoryDs...

			$("#relatedPosts").kendoMultiSelect({
				autoBind: true,
				placeholder: "Select Related Post...",
				dataTextField: "Title",
				dataValueField: "PostId",
				filter: "contains",
				dataSource: relatedPostsDs,
				value: [<cfloop from="1" to="#arrayLen(getRelatedPosts)#" index="i">
					<cfsilent>
					<cfscript>
						PostId = getRelatedPosts[i]["PostId"];
						Title = getRelatedPosts[i]["Title"];
					</cfscript>
					</cfsilent>
                    { PostId: "<cfoutput>#PostId#</cfoutput>", Title: "<cfoutput>#Title#</cfoutput>" },
                </cfloop>]
			});//...$("#relatedPosts")
			</cfif><!---<cfif not getPost[1]['IsPage']>--->
			
			<!--- --- form validation --- --->
		
			// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
			var postDetailFormValidator = $("#postDetails").kendoValidator({
				<!--- Set up custom validation rules --->
				rules: {
					<!--- title --->
					titleRequired:
					function(input){
						if (input.is("[id='title']") && $.trim(input.val()).length < 3){
							<!--- Display an error on the page. --->
							input.attr("data-titleRequired-msg", "The title must be at least 3 characters");
							<!--- Focus on the current element --->
							$( "#title" ).focus();
							return false;
						}                                    
						return true;
					},
					titleMaxLen:
					function(input){
						if (input.is("[id='title']") && $.trim(input.val()).length > 125){
							<!--- Display an error on the page. --->
							input.attr("data-titleMaxLen-msg", "The title can't have more than 125 characters");
							<!--- Focus on the current element --->
							$( "#title" ).focus();
							return false;
						}                                    
						return true;
					},
					<!--- Desc --->
					descriptionRequired:
					function(input){
						if (input.is("[id='description']") && $.trim(input.val()).length < 3){
							<!--- Display an error on the page. --->
							input.attr("data-descriptionRequired-msg", "The description is required");
							<!--- Focus on the current element --->
							$( "#description" ).focus();
							return false;
						}                                    
						return true;
					},
					descriptionLen:
					function(input){
						if (input.is("[id='description']") && $.trim(input.val()).length > 1250){
							<!--- Display an error on the page. --->
							input.attr("data-descriptionLen-msg", "The description needs to be under 1250 characters");
							<!--- Focus on the current element --->
							$( "#description" ).focus();
							return false;
						}                                    
						return true;
					}
				}
			}).data("kendoValidator");
		
			<!--- Invoked when the submit button is clicked. Instead of using '$("form").submit(function(event) {' and 'event.preventDefault();', we are using direct binding here to speed up the event. --->
			var postDetailSubmit = $('#postDetailSubmit');
			postDetailSubmit.on('click', function(e){  
                e.preventDefault();         
				if (postDetailFormValidator.validate()) {
					<!--- If the selected postType radio button is page, submit the page. Otherwise, raise a dialog asking the admin if they want to send email to subscribers --->
					if ($("input[type=radio][name=postType]:checked" ).val() == 'page' || <cfoutput>#postIsTranslation ? "true" : "false"#</cfoutput>){
						<!--- Submit the page and don't generate an email (postDetails(action, sendEmail)) --->
						postDetails('update', false);
					} else {
						<!--- Raise a prompt to see if the author wants to send email --->
						verifyPostEmail('update');
					}
				} else { //if (postDetailFormValidator.validate()) {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "There are errors", message: "Required fields have not been filled out. Please correct the highlighted fields and try again", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
						).done(function () {
						<!--- Do nothing --->
					});
				}//if (postDetailFormValidator.validate()) {
			});
		});//...document.ready
		
		function confirmPostRemoval(){
			
			<!--- Confirm post removal Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension. --->
			$.when(kendo.ui.ExtYesNoDialog.show({ 
				title: "Remove post?",
				message: "Are you sure? This will remove the post from the blog.",
				icon: "k-ext-warning",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
				height: "215px"
			})
			).done(function (response) { // If the user clicked 'yes', post it.
				if (response['button'] == 'Yes'){// remember that js is case sensitive.
					<!--- Raise a dialog asking the admin if they want to create a redirect --->
					promptForUrlRedirect('update');
				} else {
					<!--- Uncheck the remove checkbox --->
					$('#remove').prop('checked', false);
				}//..if (response['button'] == 'Yes'){
			});
		}
		
		function promptForUrlRedirect(action){
			<!--- If the post is released and it removed, prompt to see if we should create a URL redirect --->
			if ( $('#released').is(':checked') && $('#remove').is(':checked') ){
				$.when(kendo.ui.ExtYesNoDialog.show({ 
					title: "Create URL Redirect?",
					message: "Do you want to redirect this post to another URL?",
					icon: "k-ext-question",
					width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
					height: "215px"
				})
				).done(function (response) { // If the user clicked 'yes'
					if (response['button'] == 'Yes'){// remember that js is case sensitive.
						<!--- Open a new interface to enter the new URL --->
						createAdminInterfaceWindow(56,<cfoutput>#getPost[1]['PostId']#</cfoutput>)
					} else {
						<!--- postDetails(action, sendEmail) --->
						postDetails('update', false);
					}//..if (response['button'] == 'Yes'){
				});//..if ($('#released').is(':checked')){
			} else {
				<!--- postDetails(action, sendEmail) --->
				postDetails('update', false);
			}
		}
		
		<!--- Whether it was already released when this window opened: the homepage note after saving is only shown the first time (2026-10-21). --->
		var postDetailReleasedAtLoad = <cfif getPost[1]["Released"]>true<cfelse>false</cfif>;
		<!--- The blog's clock when this window opened, and when that was on this computer (see blogNowAtLoad at the top). --->
		var postDetailBlogNowAtLoad = new Date(<cfoutput>#year(blogNowAtLoad)#, #month(blogNowAtLoad) - 1#, #day(blogNowAtLoad)#, #hour(blogNowAtLoad)#, #minute(blogNowAtLoad)#, #second(blogNowAtLoad)#</cfoutput>);
		var postDetailOpenedAt = Date.now();

		function verifyPostEmail(action){
			var releasedPostEmailMode = "<cfoutput>#releasedPostEmailMode#</cfoutput>";
			var postWasMailed = <cfoutput>#postWasMailed ? "true" : "false"#</cfoutput>;
			<!--- Nothing to email: not released, or being removed. --->
			if ( !$('#released').is(':checked') || $('#remove').is(':checked') ){
				postDetails('update', false);
				return;
			}
			<!--- Scheduled: the post's date is still ahead of the blog's clock right now. savePost schedules the release, and the
			subscribers are emailed when it goes live (whatever Blog Options says), so only tell the author. --->
			var datePicker = $("#datePosted").data("kendoDateTimePicker");
			var blogNow = new Date(postDetailBlogNowAtLoad.getTime() + (Date.now() - postDetailOpenedAt));
			if (datePicker && datePicker.value() && datePicker.value() > blogNow){
				$.when(kendo.ui.ExtAlertDialog.show({
					title: "Scheduled",
					message: "This post is scheduled for " + kendo.toString(datePicker.value(), "MMM d, yyyy h:mm tt") + ". <cfoutput>#blogIsProduction ? "Subscribers will be emailed when it goes live." : (testEmailPossible ? "This is a test site, so only the blog's own address gets a test email when it goes live. Your subscribers won't be emailed." : "This is a test site, so your subscribers won't be emailed.")#</cfoutput>",
					icon: "k-ext-information",
					width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>"
				})).done(function () {
					postDetails('update', false);
				});
				return;
			}
			<!--- Blog Options, Subscriber Email = send automatically: email it the first time it is saved as released, without asking. --->
			if (releasedPostEmailMode == "auto"){
				postDetails('update', !postWasMailed);
				return;
			}
			<cfif not blogIsProduction><!--- A test site asks about a test copy to the blog's own address; without an address there is nothing to send (2026-12-23, owner). --->
			<cfif testEmailPossible>galaxieAskTestEmail(function (send) { postDetails('update', send); });<cfelse>postDetails('update', false);</cfif>
			return;
			</cfif>
			<!--- Otherwise ask, every time a released post is saved (the title says so when it was emailed before). --->
			$.when(kendo.ui.ExtYesNoDialog.show({
				title: "<cfoutput>#promptEmailTitle#</cfoutput>",
				message: "<cfoutput>#promptEmailMessage#</cfoutput>",
				icon: "k-ext-question",
				width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>",
				height: "215px"
			})
			).done(function (response) { // If the user clicked 'yes'
				if (response['button'] == 'Yes'){// remember that js is case sensitive.
					postDetails('update', true);
				} else {
					postDetails('update', false);
				}//..if (response['button'] == 'Yes'){
			});
		}
		
		<!--- Post method on the detail form called from the commentDetailFormValidator method on the detail page. The action variable will either be 'update' or 'insert'. --->
		function postDetails(action, sendEmail){
			
			<!--- Get a reference to the post editor and run a final pass to make sure any table-of-contents anchors use descriptive slugs (see rewriteTocAnchors in tinyMce.cfm) rather than the toc plugin's random mcetoc_ ids, in case the TOC was inserted/updated without triggering the editor's own ExecCommand hook for some reason. This guarantees the saved content is always clean. --->
			var postEditor = tinymce.get("<cfoutput>#selectorName#</cfoutput>");
			rewriteTocAnchors(postEditor);

			<!--- Get the post content --->
			var postContent = postEditor.getContent();
			//  Bypass ColdFusions global script protection to allow JavaScripts in a post. This is done by replacing '<script', '<style' and '<meta' with '<attachScript', '<attachStyle' and '<attachMeta' before the post content gets processed by the server. This JavaScript is in the blogJsContent.cfm template.
			var postContentNoScripts = bypassScriptProtection(postContent);

			<!--- The plugins' sections save their part first (2026-12-13; eg. which social networks the post goes to), so it's there when
			saving the post puts it live. One that fails or doesn't answer never stops the post from being saved. --->
			var pluginSaves = $.map(window.galaxiePostEditorBeforeSave || [], function (saveOne) {
				var done = $.Deferred();
				try {
					$.when(saveOne($("#postId").val())).always(function () { done.resolve(); });
				} catch (pluginError) {
					done.resolve();
				}
				setTimeout(function () { done.resolve(); }, 10000);
				return done.promise();
			});
			$.when.apply($, pluginSaves).always(function () {
			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=savePost',
				data: { // arguments
					<!--- We are going to map the extact same arguments, in order, of the method in the cfc here. Notes: we can also use 'data: $("#formName").serialize()' or use the stringify method to pass it as an array of values. --->
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					postId: $("#postId").val(),
					postType: $("input[type=radio][name=postType]:checked" ).val(),
					postAlias: $("#postAlias").val(),
					<!--- Only present in the DOM for a Post - a Page has no Date Posted field to change, so fall back to its own existing date/time unchanged, same reasoning as author above. --->
					datePosted: $("#datePosted").data("kendoDateTimePicker") ? kendo.toString($("#datePosted").data("kendoDateTimePicker").value(), 'MM/dd/yyyy') : "<cfoutput>#dateFormat(getPost[1]['DatePosted'], 'mm/dd/yyyy')#</cfoutput>",
					timePosted: $("#datePosted").data("kendoDateTimePicker") ? kendo.toString($("#datePosted").data("kendoDateTimePicker").value(), 'hh:mm tt') : "<cfoutput>#timeFormat(getPost[1]['DatePosted'], 'hh:mm tt')#</cfoutput>",
					<!--- The next two values are hidden form fields populated by the post sort date interface --->
					blogSortDate: $("#newBlogSortDate").val(),
					blogSortDateChanged: $("#blogSortDateChanged").val(),
					themeId: $("#postThemeId").val(),
					<!--- Only present in the DOM for a Post - a Page has no author field to change, so fall back to its own existing author unchanged (blog.cfc's savePost() always looks up a Users row by this value, so it can't be sent blank). --->
					author: $("#author").data("kendoDropDownList") ? $("#author").data("kendoDropDownList").value() : "<cfoutput>#getPost[1]['UserId']#</cfoutput>",
					title: $("#title").val(),
					changeTitleAndLink: $("#changeTitleAndLink").val(),
					// Pass in the contents of the editor with all <script tags replaced with attach script
					post: postContentNoScripts,
					<!--- Get the value of the checkboxes --->
					released: $('#released').is(':checked'), // checkbox boolean value.
					allowComment: $('#allowComment').is(':checked'), // checkbox boolean value.
					promote: $('#promote').is(':checked'), // checkbox boolean value.
					<!--- Only present in the DOM for a Post, same as promote above - jQuery on a missing selector safely returns false rather than throwing. --->
					displayOnRss: $('#displayOnRss').is(':checked'), // checkbox boolean value (the Feeds row's Main feed tile since 2026-12-14).
					<!--- The Feeds row's custom feed picks (2026-12-14); none for a page. --->
					postFeeds: typeof window.galaxiePostFeeds === "function" && $("#pfFeeds").length ? window.galaxiePostFeeds() : "",
					// Who can read this (2026-11-19): '' = everyone, members, or groups:,1,4, (step 3; checked again on the server).
					readAccess: galaxieReadAccess('readAccess'),
					remove: $('#remove').is(':checked'), // checkbox boolean value.
					redirectUrl: $("#redirectUrl").val(),
					redirectType: $("#redirectType").val(),
					description: $('#description').val(), 
					<!--- We are storing the post categories in a hidden field in order to preserve the selected category order --->
					postCategories: $("#selectedPostCategories").val(),
					<!--- These multi-selects are in an array. We need to use the toString method to turn the array into comma separated values postCategories: $("#postCategories").data("kendoMultiSelect").value().toString(), --->
					<!--- Only present in the DOM for a Post - a Page has neither the field nor the widget, so guard the same way pageCollectionIdList already does below. --->
					postTags: $("#postTags").data("kendoMultiSelect") ? $("#postTags").data("kendoMultiSelect").value().toString() : "",
					relatedPosts: $("#relatedPosts").data("kendoMultiSelect") ? $("#relatedPosts").data("kendoMultiSelect").value().toString() : "",
				pageCollectionIdList: $("#postPageCollections").data("kendoMultiSelect") ? $("#postPageCollections").data("kendoMultiSelect").value().toString() : "",
					<!--- The following media items are held in hidden forms. There should only be zero or one value that is sent --->
					imageMediaId: $("#imageMediaId").val(),
					videoMediaId: $("#videoMediaId").val(),
					videoMediaId: $("#mapId").val(),
					emailSubscriber: sendEmail,
					restoredFrom: $("#restoredFrom").val()
				},
				dataType: "json",
				success: postDetailsResult, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {
				<!--- This is a secured function. Display the login screen. --->
				if (jqXHR.status === 403) { 
					createLoginWindow(); 
				} else {//...if (jqXHR.status === 403) { 
					<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the savePost function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
						).done(function () {
						<!--- Do nothing --->
					});
				}//...if (jqXHR.status === 403) { 
			});//...jQuery.ajax({
			});//...$.when.apply($, pluginSaves)
		};
		
		function postDetailsResult(response){
			<!--- Are the credentials correct? --->
			if (JSON.parse(response.success) == true){
				// Refresh the <cfif application.kendoCommercial>kendo<cfelse>jsgrid</cfif> grid 
			<cfif application.kendoCommercial and 1 eq 2><!---We are not using the Kendo grids right now.--->
				$('#postsGrid').data('kendoGrid').dataSource.read();
			<cfelse>
				<!--- Try to refresh the post grid by refreshing the window. It may not be open so we are using a try block --->
				try {
					$("#PostsWindow").data("kendoWindow").refresh();
				} catch (error) {
					<!--- Do nothing --->
				}
				<!--- Pages are a separate grid/window (id 57) from Posts - same try-block refresh, copied from the block above, so saving a Page actually refreshes the Pages grid too. --->
				try {
					$("#PageWindow").data("kendoWindow").refresh();
				} catch (error) {
					<!--- Do nothing --->
				}
			</cfif>
				<!--- Saved: the autosave copies are no longer needed (2026-11-18). --->
				if (window.galaxiePostAutosaveDone) { window.galaxiePostAutosaveDone(); }
				<!--- Promoted and scheduled (2026-11-20, owner): say it goes to the top when it's released. Read before the window closes. --->
				var promotedWhen = null;
				if ($('#promote').is(':checked') && !$('#released').is(':checked') && $("#datePosted").data("kendoDateTimePicker")) {
					var whenOut = $("#datePosted").data("kendoDateTimePicker").value();
					if (whenOut && whenOut > new Date()) { promotedWhen = whenOut; }
				}
				<!--- Close the window --->
				jQuery('#postDetailWindow').kendoWindow('destroy');
				if (promotedWhen) {
					kendo.ui.ExtAlertDialog.show({ title: "Promoted when it goes out", message: "This post goes out " + kendo.toString(promotedWhen, "dddd, MMMM d 'at' h:mm tt") + ". Promote is checked, so it will be pinned at the top of your home page as an announcement, and it stays there until you uncheck Promote.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
				}
				<!--- Just released (2026-10-21, owner): say whether it's on the homepage, and offer Configure Homepage when it isn't. --->
				var frontPage = response.frontPage || {};
				if (!postDetailReleasedAtLoad && frontPage.message){
					if (frontPage.onFrontPage == "yes"){
						kendo.ui.ExtAlertDialog.show({ title: "Released", message: frontPage.message, icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
					} else {
						$.when(kendo.ui.ExtYesNoDialog.show({ title: "Released", message: frontPage.message, icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "260px" })
						).done(function (answer) {
							if (answer['button'] == 'Yes'){ createAdminInterfaceWindow(70, frontPage.open || ""); }
						});
					}
				}
			} else {
				<!--- Alert the user that the process has failed. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: response.checkNotes ? "Not published" : "Error saving post", message: response.errorMessage, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: response.checkNotes ? "260px" : "125px" }) // or k-ext-error, k-ext-question
				).done(function () {
					<!--- Do nothing --->
				});
			}//..if (JSON.parse(response.success) == true){
		}//function postDetailsResult(response){
		
	<cfif postRemoved>	
		// Asks first (owner 11-02): this deletes the post for good.
		function deletePost(){
			galaxieConfirm("Delete this <cfoutput>#getPost[1]['IsPage'] ? "page" : "post"#</cfoutput>?", "You can bring it back for 30 days from Deleted posts and pages<cfif len(postRedirectUrl)>, but its redirect is deleted</cfif>.", deletePostNow);
		}
		function deletePostNow(){

			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=deletePost',
				data: { // arguments
					<!--- We are going to map the extact same arguments, in order, of the method in the cfc here. Notes: we can also use 'data: $("#formName").serialize()' or use the stringify method to pass it as an array of values. --->
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					postId: <cfoutput>#getPost[1]['PostId']#</cfoutput>
				},
				dataType: "json",
				success: deletePostResult, // calls the result function.
				error: function(ErrorMsg) {
					console.log('Error' + ErrorMsg);
				}
			<!--- Extract any errors. This is a new jQuery promise based function as of jQuery 1.8. --->
			}).fail(function (jqXHR, textStatus, error) {
				<!--- This is a secured function. Display the login screen. --->
				if (jqXHR.status === 403) { 
					createLoginWindow(); 
				} else {//...if (jqXHR.status === 403) { 
					<!--- The full response is: jqXHR.responseText, but we just want to extract the error. --->
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the deletePost function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
						).done(function () {
						<!--- Do nothing --->
					});
				}//...if (jqXHR.status === 403) { 
			});//...jQuery.ajax({
		};//function deletePost(){
		
		function deletePostResult(response){
			<!--- Are the credentials correct? --->
			if (JSON.parse(response.success) == true){
				// Refresh the <cfif application.kendoCommercial>kendo<cfelse>jsgrid</cfif> grid 
			<cfif application.kendoCommercial and 1 eq 2><!---We are not using the Kendo grids right now.--->
				$('#postsGrid').data('kendoGrid').dataSource.read();
			<cfelse>
				<!--- Try to refresh the post grid by refreshing the window. It may not be open so we are using a try block --->
				try {
					$("#PostsWindow").data("kendoWindow").refresh();
				} catch (error) {
					<!--- Do nothing --->
				}
				<!--- Pages are a separate grid/window (id 57) from Posts - same try-block refresh, copied from the block above, so deleting a Page actually refreshes the Pages grid too. --->
				try {
					$("#PageWindow").data("kendoWindow").refresh();
				} catch (error) {
					<!--- Do nothing --->
				}
			</cfif>
				<!--- Close the window --->
				if (window.galaxiePostAutosaveDone) { window.galaxiePostAutosaveDone(); }
				jQuery('#postDetailWindow').kendoWindow('destroy');
			} else {
				<!--- Alert the user that the process has failed. --->
				$.when(kendo.ui.ExtAlertDialog.show({ title: "Error deleting post", message: response.errorMessage, icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", height: "125px" }) // or k-ext-error, k-ext-question
				).done(function () {
					<!--- Do nothing --->
				});
			}//..if (JSON.parse(response.success) == true){
		}
		
	</cfif>
		
		<!--- Helper functions for the noData templates This adds a new option to the post author multi-select --->
        function addNewPostAuthor(userId,fullName) {
			<!--- Get the multiselect --->
			var multiSelect = $("#author").data("kendoMultiSelect"); 
			<!--- Get the datasource --->
            var multiSelectDs = $("#author").data("kendoMultiSelect").dataSource;
			

			<!--- Add the new item to the multiselects datasource --->
			multiSelectDs.add({
				UserId: userId,
				FullName: fullName 
			});
			
			<!--- Select the inserted value that was just added- it's in the last position in the list --->
			multiSelectDs.one("sync", function() {
				multiSelect.select(multiSelectDs.view().length - 1);
			});
			
			<!--- Sync the the datasource --->
			multiSelectDs.sync();
        };
		
		<!--- This adds a new option to the post category multi-select --->
        function addNewPostCategory(categoryId,category) {
			<!--- Get the multiselect --->
			var multiSelect = $("#postCategories").data("kendoMultiSelect"); 
			<!--- Get the datasource --->
            var multiSelectDs = $("#postCategories").data("kendoMultiSelect").dataSource;
			
			<!--- 2026-10-10: the new category was never selected. This used to add it, then wait for a "sync" event before
			selecting it - but this list's data source only reads (it has no create transport), so it never synced and the
			selection never ran; MultiSelect also has no select(index) like a DropDownList. Instead: clear the search text
			that is still filtering the list (eg. "Gotcha's"), add the item, and add its id to the picker's selected values. --->
			multiSelect.input.val("");
			multiSelectDs.filter([]);
			multiSelectDs.add({
				CategoryId: categoryId,
				Category: category
			});
			var selectedCategoryIds = multiSelect.value().slice();
			selectedCategoryIds.push(categoryId);
			multiSelect.value(selectedCategoryIds);
			multiSelect.close();
        };
		
		<!--- This adds a new option to the post tags multi-select --->
        function addNewPostTag(tagId,tag) {
			
			<!--- Get the multiselect --->
			var multiSelect = $("#postTags").data("kendoMultiSelect"); 
			<!--- Get the datasource --->
            var multiSelectDs = $("#postTags").data("kendoMultiSelect").dataSource;
		
			<!--- 2026-10-10: same fix as addNewPostCategory above - the old sync-then-select never ran. --->
			multiSelect.input.val("");
			multiSelectDs.filter([]);
			multiSelectDs.add({
				TagId: tagId,
				Tag: tag
			});
			var selectedTagIds = multiSelect.value().slice();
			selectedTagIds.push(tagId);
			multiSelect.value(selectedTagIds);
			multiSelect.close();
        };
		
	</script>
		
	<!--- Admin layout (2026-10-15): every other admin window uses a 20% label column; the post editor keeps 10% on purpose, so TinyMCE stays wide. --->
<form id="postDetails" data-role="validator">
	<input type="hidden" name="postId" id="postId" value="<cfoutput>#getPost[1]['PostId']#</cfoutput>" />
	<!--- Set when Restore in the Revision history window put an older copy in the editor (2026-11-18): that save is kept as Restored. --->
	<input type="hidden" name="restoredFrom" id="restoredFrom" value="" />
	<!--- Autosave (2026-11-18): shown when changes that weren't saved were left behind (script at the end of this file). --->
	<div id="postAutosaveBar" style="display: none; margin: 0 0 10px 0;"><blockquote class="k-notification-info"><p id="postAutosaveText"></p></blockquote><div id="postAutosaveCompare" style="display: none; margin-top: 8px;"></div></div>
	<!--- Pass the current alias --->
	<input type="hidden" name="postAlias" id="postAlias" value="<cfoutput>#replace(getPost[1]['PostAlias'], '"', '&quot;', 'all')#</cfoutput>" />
	<!--- Pass a form to determine if we can change the title and the link when the title is changed. --->
	<!--- Before release the link follows the title, unless the alias was set by hand (2026-11-11, owner hit it 11-08 publishing /roadmap: a
	custom alias went back to the title's on every save). An alias that isn't the title's own is kept; the Alias window sets this to 0 too. --->
	<input type="hidden" name="changeTitleAndLink" id="changeTitleAndLink" value="<cfif not getPost[1]['Released'] and (not len(getPost[1]['PostAlias']) or getPost[1]['PostAlias'] eq application.blog.makeAddress(getPost[1]['Title'], getPost[1]['IsPage'] ? 'page' : 'post', val(getPost[1]['PostId'])))>1<cfelse>0</cfif>" />
	<!--- Pass the imageMediaId for new images or videos that have been uploaded --->
	<input type="hidden" name="imageMediaId" id="imageMediaId" value="" />
	<!-- Pass the mediaId for a video -->
	<input type="hidden" name="videoMediaId" id="videoMediaId" value="" />
	<!-- Pass the mapId for a static map -->
	<input type="hidden" name="mapId" id="mapId" value="" />
	<!--- The post theme id allows authors to select a certain theme to be displayed when this post is viewed. --->
	<input type="hidden" name="postThemeId" id="postThemeId" value="<cfoutput>#getPost[1]['ThemeRef']#</cfoutput>" />
	<!--- The post sort date is used to sort the posts on the main blog page. --->
	<input type="hidden" name="newBlogSortDate" id="newBlogSortDate" value="<cfoutput>#getPost[1]['BlogSortDate']#</cfoutput>" />
	<!--- We need to track if the blogSortDate has changed when using the blogSortDate.cfm adminInterface template in order to sync the dates --->
	<input type="hidden" name="blogSortDateChanged" id="blogSortDateChanged" value="<cfoutput>#blogSortDateIsDifferent#</cfoutput>" />
	<!--- Pass the csrfToken --->
	<input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
	<!--- We need to store the categories since the postCategories Kendo multiselect widget does not pass them in order --->
	<input type="hidden" name="selectedPostCategories" id="selectedPostCategories" value="<cfoutput>#thisSelectedCategoryIdList#</cfoutput>" />
	<!--- Redirects. These values are only used when the post is being removed and there is a new URL --->
	<input type="hidden" name="redirectUrl" id="redirectUrl" value="<cfoutput>#replace(getPost[1]['RedirectUrl'] ?: "", '"', '&quot;', 'all')#</cfoutput>" />
	<!--- We need to store the categories since the postCategories Kendo multiselect widget does not pass them in order --->
	<input type="hidden" name="redirectType" id="redirectType" value="<cfoutput>#getPost[1]['RedirectType']#</cfoutput>" />
	
	<table align="center" class="k-content tableBorder" width="100%" cellpadding="2" cellspacing="0">
	  <cfsilent>
		<!---The first content class in the table should be empty. --->
		<cfscript>
			thisContentClass = HtmlUtilsObj.getKendoClass('');
			// Set the colspan property for borders
			thisColSpan = "2";
		</cfscript>
	  </cfsilent>
	<!--- Delete post interface (only shows up when a post is removed) --->
	<cfif postRemoved>	
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
    <cfif session.isMobile or session.isTablet>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<cfoutput>#postRemovedHtml#</cfoutput>
		</td>
	   </tr>
	<cfelse><!---<cfif session.isMobile or session.isTablet>--->
	  <tr>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<cfoutput>#postRemovedHtml#</cfoutput>
		</td>
	  </tr>
	</cfif><!---<cfif session.isMobile or session.isTablet>--->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	</cfif>
			
	  <tr height="1px">
		  <td align="left" valign="top" colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<!--- At the top, as in Create (2026-11-08, owner: "keep both interfaces identical"). --->
	<!--- The same choices, headings and words as Create (newPost.cfm), 11-03 (owner: Edit showed fewer). Booking and Shop are offered on a
	blog post too: saving one makes it a page. A post can't become a Page Collection (a different thing), so that row says so. A scene is
	shown on the post, which keeps its type: the row opens the scene, or makes one for this post (the Scene editor, new:postId). --->
	<cfsilent>
	<cfscript>
		postScenes = application.blog.getScenes();
		postSceneAlias = postScenes.getPostScene(getPost[1]['PostId']);
		postSceneId = len(postSceneAlias) ? postScenes.getSceneIdByAlias(postSceneAlias) : 0;
		postSceneIsFull = postSceneId gt 0 and postSceneAlias neq "post-hero-" & getPost[1]['PostId'];
		postSceneName = postSceneIsFull ? (postScenes.getScene(postSceneId).name ?: postSceneAlias) : "";
	</cfscript>
	</cfsilent>
	<!--- Blog post and Page: the same rows as Create (postKindRows.cfm, 2026-11-08). --->
	<cfscript>
		pkMode = "edit";
		pkPart = "kind";
		pkSmall = smallScreen;
	</cfscript>
	<cfinclude template="postKindRows.cfm">
	<!--- Event preview (owner, 10-16): the event card exactly as visitors see it at the top of the post - the same
	application.events.renderCard call blogContentHtml.cfm makes. Refreshed from the server after the event window saves. --->
	  <tr class="postEventRow">
		<td colspan="2" class="<cfoutput>#thisContentClass#</cfoutput>">
			<div class="k-form-hint">How visitors see it, below the post's picture:</div>
			<div id="postEventPreview" style="margin-top: 6px;"><cfif postIsEvent><cfoutput>#application.events.renderCard(postId = getPost[1]['PostId'], title = getPost[1]['Title'], postUrl = application.blog.makeLink(isPage = getPost[1]["IsPage"], postAlias = getPost[1]["PostAlias"], datePosted = getPost[1]["DatePosted"]), preview = true)#</cfoutput></cfif></div>
		</td>
	  </tr>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">

		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif not getPost[1]['IsPage']>
    <cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
		<label for="datePosted">Date Posted:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input id="datePosted" name="datePosted" value="<cfoutput>#dateTimeFormat(getPost[1]['DatePosted'], "medium")#</cfoutput>" style="width: 58%" />
				<!--- Moved here from the Misc section at the bottom of the form, right next to the date picker where it's more visible, and sized small to fit alongside it on mobile too. --->
				<cfif postRights.release><button id="scheduleRelease" class="k-button normalFontWeight" type="button" style="width: 36%; min-width: 78px;" onClick="createAdminInterfaceWindow(69,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Pick a date and time for it to go live">Schedule</button></cfif>
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr>
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%"> 
			<label for="datePosted">Date Posted:</label>
		</td>
		<td class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- Using a table to constrain the time picker after it changes --->
			<table cellpadding="5" cellspacing="0" width="100%">
				<tr>
					<td width="40%">
						<input id="datePosted" name="datePosted" value="<cfoutput>#dateTimeFormat(getPost[1]['DatePosted'], "medium")#</cfoutput>" style="width: 100%" /> 
					</td>
					<td width="60%">
						<!--- Moved here from the Misc section at the bottom of the form, right next to Sort Date where it's more visible. Placed first/ahead of Sort Date since it's expected to be used more often. --->
						<cfif postRights.release><button id="scheduleRelease" class="k-button normalFontWeight" type="button" style="width: 100px" onClick="createAdminInterfaceWindow(69,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Pick a date and time for it to go live">Schedule</button></cfif>
						<button id="sortDate" class="k-button normalFontWeight" type="button" style="width: 115px; margin-left: 4px;" onClick="createAdminInterfaceWindow(43,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Change where it falls in the order of posts, not its date">Sort Date</button>
					</td>
				</tr>
			</table>
		</td>
	  </tr>
	</cfif>
	<!--- Pages have no user-facing Date Posted / Schedule Release / Sort Date - those are tied to a publish date, which a Page does not have. --->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	</cfif><!---<cfif not getPost[1]['IsPage']> (and its border: a page has no row here, 2026-11-11) --->
	<cfif not getPost[1]['IsPage']>
	  <cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
		<label for="post">Author:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<select id="author" style="width: 95%"></select>
			<!--- Inline template to add a new user. --->
			<script id="addUser" type="text/x-kendo-tmpl">
				<div>
					Author not found.<cfif postRights.users> Do you want to add '#: instance.filterInput.val() #'?</cfif>
				</div><cfif postRights.users>
				<br />
				<button class="k-button" onclick="createAdminInterfaceWindow(7, #= kendo.htmlEncode(JSON.stringify(instance.filterInput.val())) #, 'addUser')">Add Author</button></cfif>
			</script> 
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <!-- Form content -->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
		<label for="post">Author:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<select id="author" style="width: 50%"></select>
			<!--- Inline template to add a new user. --->
			<script id="addUser" type="text/x-kendo-tmpl">
				<div>
					Author not found.<cfif postRights.users> Do you want to add '#: instance.filterInput.val() #'?</cfif>
				</div><cfif postRights.users>
				<br />
				<button class="k-button" onclick="createAdminInterfaceWindow(7, #= kendo.htmlEncode(JSON.stringify(instance.filterInput.val())) #, 'addUser')">Add Author</button></cfif>
			</script>  
		</td>
	  </tr>
	</cfif>
	<!--- Pages have no user-facing Author field - the dropdown still exists in the DOM/JS for the underlying save, just hidden here. --->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	</cfif><!---<cfif not getPost[1]['IsPage']> (and its border: a page has no row here, 2026-11-11) --->
	  <!-- Form content -->
  	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
		<label for="post">Title:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<input type="text" id="title" name="title" value="<cfoutput>#replace(getPost[1]['Title'], '"', '&quot;', 'all')#</cfoutput>" placeholder="The heading of your post or page" class="k-textbox" style="width: calc(95% - 80px)" onChange="javascript:checkTitle();" /><button id="changeAlias" class="k-button normalFontWeight" type="button" style="margin-left: 4px;" onClick="createAdminInterfaceWindow(23,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="The last part of the post's address (its link)">Alias</button>
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
		<label for="post">Title:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<input type="text" id="title" name="title" value="<cfoutput>#replace(getPost[1]['Title'], '"', '&quot;', 'all')#</cfoutput>" placeholder="The heading of your post or page" class="k-textbox" style="width: 66%" onChange="javascript:checkTitle();" /><button id="changeAlias" class="k-button normalFontWeight" type="button" style="margin-left: 4px;" onClick="createAdminInterfaceWindow(23,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="The last part of the post's address (its link)">Alias</button>
		</td>
	  </tr>
	</cfif>
	<!--- The post's language and its translations (5.35): only on a blog with more than one language, shown to readers or not. --->
	<cfif application.blog.hasExtraLanguages() and isNumeric(URL.optArgs)><cfinclude template="postTranslations.cfm"></cfif>
	<!--- Forms shown below this post's text, chosen under "Show on" in the form editor (2026-10-13), so nobody wonders where they come from. --->
	<cfif structKeyExists(application, "webForms") and isNumeric(URL.optArgs)>
		<cfset postWebFormPlacements = application.webForms.getPlacementsForPost(val(URL.optArgs))>
		<cfif arrayLen(postWebFormPlacements)>
			<cfscript>
				postWebFormNotes = [];
				for (thisPlacement in postWebFormPlacements) {
					arrayAppend(postWebFormNotes, encodeForHtml(thisPlacement.title) & " (" & (thisPlacement.showForm and thisPlacement.showList ? "form and sign-up list" : (thisPlacement.showList ? "sign-up list" : "form")) & ")");
				}
			</cfscript>
		  <tr>
			<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
				<div class="k-form-hint">Shows below the text: <cfoutput>#arrayToList(postWebFormNotes, ", ")#</cfoutput>. Change this under <a href="javascript:createAdminInterfaceWindow(83);">Forms</a>.</div>
			</td>
		  </tr>
		</cfif>
	</cfif>
		
		<!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<!--- Description, and a page's Page Collections, right under Title (owner, 2026-11-09: at the bottom, where an article has
	its related posts, they were easy to miss). --->
	  <!-- Form content -->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="description">Description:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<textarea id="description" name="description" maxlength="1250" class="k-textbox" style="width:95%" placeholder="A short summary for search engines and social media."><cfoutput>#getPost[1]['Description']#</cfoutput></textarea>
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<label for="description">Description:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<textarea id="description" name="description" maxlength="1250" class="k-textbox" style="width: 66%" placeholder="A short summary for search engines and social media."><cfoutput>#getPost[1]['Description']#</cfoutput></textarea>
		</td>
	  </tr>
	</cfif>
	<!--- Categories right under Description (owner, 2026-12-14: "more logical in the way that the posts are constructed"; Tags stay lower down, near Related Posts). --->
	<!--- Border + Categories together (Post only) - a Page uses Page Collections exclusively, not both, to avoid reintroducing the tangled category-based membership the redesign replaced. --->
	<cfif not getPost[1]['IsPage']>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="postCategories">Categories:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<!--- Inline template to add a new category. --->
			<select id="postCategories" style="width: 95%"></select>
			<!--- Inline template to add a new category. Note: the noData templates are different depending upon the widget.--->
			<script id="addCategoryNoData" type="text/x-kendo-tmpl">
				# var value = instance.input.val(); #
				# var id = instance.element[0].id; #
				<div>
					Category not found.<cfif postRights.terms> Do you want to add new category - '#: value #' ?</cfif>
				</div><cfif postRights.terms>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(12,#= kendo.htmlEncode(JSON.stringify(value)) #)" ontouchend="createAdminInterfaceWindow(12,#= kendo.htmlEncode(JSON.stringify(value)) #)" title="Make a new category with this name">Add new item</button></cfif>
			</script>
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<label for="postCategories">Categories:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- Inline template to add a new category. --->
			<select id="postCategories" style="width: 95%"></select>
			<!--- Inline template to add a new category. Note: the noData templates are different depending upon the widget.--->
			<script id="addCategoryNoData" type="text/x-kendo-tmpl">
				# var value = instance.input.val(); #
				# var id = instance.element[0].id; #
				<div>
					Category not found.<cfif postRights.terms> Do you want to add new category - '#: value #' ?</cfif>
				</div><cfif postRights.terms>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(12,#= kendo.htmlEncode(JSON.stringify(value)) #)" ontouchend="createAdminInterfaceWindow(12,#= kendo.htmlEncode(JSON.stringify(value)) #)" title="Make a new category with this name">Add new item</button></cfif>
			</script>
		</td>
	  </tr>
	</cfif>
	</cfif><!---<cfif not getPost[1]['IsPage']> (Categories) ---->
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<!--- Who can read this, under Description (owner, 2026-12-03), and on a post under its Categories. --->
	<cfscript>
		raMode = "edit";
		raSmall = smallScreen;
		raValue = structKeyExists(getPost[1], "ReadAccess") ? trim(getPost[1]["ReadAccess"]) : "";
	</cfscript>
	<cfinclude template="postReadAccessRow.cfm">
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<cfif getPost[1]['IsPage']>
	  <!--- Which Page Collection(s) this Page belongs to - a Page's counterpart to a Post's Categories, the only place this membership is set (never curated from inside the Collection itself). Same noData "not found, add it?" pattern as Category/Tag - here it fires whenever none exist yet at all, not just when a search finds nothing. --->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="postPageCollections">Page Collections:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<select id="postPageCollections" multiple="multiple" style="width: 95%">
				<cfloop array="#getAllPageCollectionsForDropdown#" index="pcOption">
					<option value="<cfoutput>#pcOption.pageCollectionId#</cfoutput>"><cfoutput>#pcOption.title#</cfoutput></option>
				</cfloop>
			</select>
			<script id="addPageCollectionNoData" type="text/x-kendo-tmpl">
				<div>
					No page collections exist yet.
				</div>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(24,'newPageCollection')" ontouchend="createAdminInterfaceWindow(24,'newPageCollection')">Create one</button>
			</script>
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<label for="postPageCollections">Page Collections:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<select id="postPageCollections" multiple="multiple" style="width: 95%">
				<cfloop array="#getAllPageCollectionsForDropdown#" index="pcOption">
					<option value="<cfoutput>#pcOption.pageCollectionId#</cfoutput>"><cfoutput>#pcOption.title#</cfoutput></option>
				</cfloop>
			</select>
			<script id="addPageCollectionNoData" type="text/x-kendo-tmpl">
				<div>
					No page collections exist yet.
				</div>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(24,'newPageCollection')" ontouchend="createAdminInterfaceWindow(24,'newPageCollection')">Create one</button>
			</script>
		</td>
	  </tr>
	</cfif>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	</cfif>
	<!--- Layout, under Title and Description (owner, 2026-11-08; Description moved above it 11-09). --->
	<cfset pkPart = "layout">
	<cfinclude template="postKindRows.cfm">
		<!-- Form content -->
	  <!-- Hero and cover -->
	  <!--- The hero and the cover side by side, each with its own button (11-02, owner) - see heroCoverBlock.cfm. --->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<div id="mediaPreview" name="mediaPreview"><cfinclude template="heroCoverBlock.cfm"></div>
		</td>
	  </tr>
	<cfelse>
	  <tr valign="middle">
		<!--- Plain with a colon, like the labels around it; in both Create and Edit Post only Blog post and Page are bold (owner, 2026-11-08). --->
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 15%;">
			<h4 class="adminBlockHeading"><label id="heroRowLabel"><cfif postSceneIsFull>Scene:<cfelse>Hero:</cfif></label></h4>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<div id="mediaPreview" name="mediaPreview"><cfinclude template="heroCoverBlock.cfm"></div>
		</td>
	  </tr>
	</cfif>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>  
	<!-- Form content -->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="post">Custom Code:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<button id="jsonLd" class="k-button normalFontWeight" type="button" style="width: 175px" onClick="createAdminInterfaceWindow(46,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="CSS for this post only">CSS</button>
<cfif postRights.scripts>			<button id="changeAlias" class="k-button normalFontWeight" type="button" style="width: 175px" onClick="createAdminInterfaceWindow(47,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="JavaScript for this post only">JavaScript</button></cfif>
			<button id="jsonLdTop" class="k-button normalFontWeight" type="button" style="width: 175px" onClick="createAdminInterfaceWindow(15,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Structured data that helps search engines understand this post">JSON-LD (SEO)</button>
			<!--- Scene and Hero text moved into the Hero editor's ribbon and menus (2026-10-20). --->
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<label for="post">Custom Code:</label>
		</td>
		<td align="center" class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- Inner table --->
			<table align="center" class="<cfoutput>#thisContentClass#</cfoutput>" width="100%" cellpadding="5" cellspacing="0">
				<tr>
					<td width="20%">
						<button id="postHeader" class="k-button normalFontWeight" type="button" style="width: 165px" onClick="createAdminInterfaceWindow(42,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Optional code for this post: scripts, styles, includes and Galaxie Blog directives">Post Header</button>
					</td>
					<!--- Scene and Hero text moved into the Hero editor's ribbon and menus (2026-10-20). --->
					<td width="20%">
						<button id="cssButton" class="k-button normalFontWeight" type="button" style="width: 125px" onClick="createAdminInterfaceWindow(46,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="CSS for this post only">CSS</button>
					</td>
<cfif postRights.scripts>					<td width="20%">
						<button id="javascriptButton" class="k-button normalFontWeight" type="button" style="width: 125px" onClick="createAdminInterfaceWindow(47,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="JavaScript for this post only">JavaScript</button>
					</td></cfif>
					<td width="20%">
						<button id="jsonLd" class="k-button normalFontWeight" type="button" style="width: 165px" onClick="createAdminInterfaceWindow(15,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Structured data that helps search engines understand this post">JSON-LD (SEO)</button>
					</td>
				</tr>
			</table>
		</td>
	  </tr>
	</cfif>
	<script>
		// Promote on a post that isn't out yet (2026-11-20, owner): say it goes to the top when it's released.
		$(document).off("change.galaxiePromote").on("change.galaxiePromote", "#promote", function () {
			if (!this.checked || $("#released").is(":checked") || !$("#datePosted").data("kendoDateTimePicker")) { return; }
			var whenOut = $("#datePosted").data("kendoDateTimePicker").value();
			if (whenOut && whenOut > new Date()) {
				kendo.ui.ExtAlertDialog.show({ title: "Promoted when it goes out", message: "This post goes out " + kendo.toString(whenOut, "dddd, MMMM d 'at' h:mm tt") + ". With Promote checked, it will be pinned at the top of your home page as an announcement when it's released, and it stays there until you uncheck Promote.", icon: "k-ext-information", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
			}
		});
	</script>
	<!-- Form content -->
	<!-- ****************************************** TinyMce Editor ****************************************** -->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<div id="dynamicGalleryInputFields" name="dynamicGalleryInputFields"></div>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="<cfoutput>#selectorName#</cfoutput>">Post:</label>   
		</td>
	  </tr>
	  <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<div id="postLayoutNote" class="k-form-hint" style="<cfif postSceneIsFull>display: block;<cfelse>display: none;</cfif> margin-bottom: 6px;">This appears after the scene. Leave it empty if the scene is the whole <cfif getPost[1]['IsPage']>page<cfelse>post</cfif>.</div>
			<input type="text" id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>" />
			<div class="k-form-hint" style="margin-top: 6px; font-size: 12px;"><i class="fa-solid fa-code-compare"></i>&nbsp;<a href="javascript:createAdminInterfaceWindow(130, <cfoutput>#val(getPost[1]['PostId'])#</cfoutput>);">Revision History</a> (<span class="postRevisionCount"><cfoutput>#postRevisionCount#</cfoutput></span>)</div>
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr>
		<td align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%"><div id="dynamicGalleryLabel"></div></td>
		<td class="<cfoutput>#thisContentClass#</cfoutput>"><div id="dynamicGalleryInputFields" name="dynamicGalleryInputFields"></div></td>
	  </tr>
	  <tr valign="middle">
		<td align="right" valign="middle" height="35" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
		<label for="<cfoutput>#selectorName#</cfoutput>">Post:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>"> 
		<div id="postLayoutNote" class="k-form-hint" style="<cfif postSceneIsFull>display: block;<cfelse>display: none;</cfif> margin-bottom: 6px;">This appears after the scene. Leave it empty if the scene is the whole <cfif getPost[1]['IsPage']>page<cfelse>post</cfif>.</div>
		<input type="text" id="<cfoutput>#selectorName#</cfoutput>" name="<cfoutput>#selectorName#</cfoutput>" />
			<div class="k-form-hint" style="margin-top: 6px; font-size: 12px;"><i class="fa-solid fa-code-compare"></i>&nbsp;<a href="javascript:createAdminInterfaceWindow(130, <cfoutput>#val(getPost[1]['PostId'])#</cfoutput>);">Revision History</a> (<span class="postRevisionCount"><cfoutput>#postRevisionCount#</cfoutput></span>)</div>
		</td>
	  </tr>
	</cfif>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	<!-- Form content -->
	<!--- Nothing in this row is for a phone. --->
	<cfif not smallScreen>
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<i class="far fa-eye"></i> 
			<label for="post">Display:</label>
		</td>
		<td align="center" class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- Inner table --->
			<table align="center" class="<cfoutput>#thisContentClass#</cfoutput>" width="100%" cellpadding="5" cellspacing="0">
				<tr>
					<td width="20%" align="left">
						<cfset postUrl = application.blog.makeLink(
							isPage=getPost[1]["IsPage"], 
							postAlias=getPost[1]["PostAlias"], 
							datePosted=getPost[1]["DatePosted"])>
						<button id="postPreview" class="k-button normalFontWeight" type="button" style="width: 165px" onClick="window.open('<cfoutput>#postUrl#</cfoutput>?showPendingPosts');" title="See it as visitors will, in a new tab">Preview</button>
					</td>
					<td width="20%" align="left">
						<button id="setTheme" class="k-button normalFontWeight" type="button" style="width: 165px" onClick="createAdminInterfaceWindow(44,<cfoutput>#getPost[1]['PostId']#</cfoutput>)" title="Give it a theme of its own, apart from the blog's">Set Theme</button>
					</td>
					<!--- JSON-LD (SEO) moved up to Custom Code, and Alias beside the Title (owner 2026-11-20). --->
					<td width="20%" align="left"></td>
					<td width="20%" align="left"></td>
					<!--- The Event button moved up: Event is a Post Type now, with Event details beside it (2026-10-16). --->
					<td width="20%" align="left">
<!--- Schedule Release moved up next to the Date Posted picker, see the Date Posted row near the top of the form. --->
					</td>
				</tr>
			</table>
		</td>
	  </tr>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	</cfif><!---<cfif not smallScreen>--->
	  <!-- Form content -->
	  <tr>
	  <cfif not smallScreen>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%"></td>
	  </cfif>
		<td align="center" class="<cfoutput>#thisContentClass#</cfoutput>" <cfif smallScreen>colspan="2"</cfif>>
			<table align="center" class="<cfoutput>#thisContentClass#</cfoutput>" width="100%" cellpadding="5" cellspacing="0" border="0">
				<tr>
					<td width="25%" align="left">
						<cfsilent>
							<!--- This field may not be defined (it may be null in the database) --->
							<cfscript>
								if (structKeyExists(getPost[1], "Released" )) {
									released = getPost[1]["Released"];
								} else {
									released = 0;
								}
							</cfscript>
						</cfsilent>
						<!--- Without Release Posts (2026-12-16) it says where the post stands; the box stays, hidden, for the code that reads it. --->
						<cfif not postRights.release><span style="display: none;"></cfif>
						<input class="k-checkbox" id="released" name="released" type="checkbox" <cfif released>checked</cfif> class="normalFontWeight">
						<label for="released">Released</label>
						<cfif not postRights.release></span><cfif released>Released<cfelse>Draft<div class="k-form-hint" style="display: block;">Your role can't publish. Someone who can will release it.</div></cfif></cfif>
					</td>
					<td width="25%" align="left">
						<cfsilent>
							<!--- This field may not be defined (it may be null in the database) --->
							<cfscript>
								if (structKeyExists(getPost[1], "AllowComment" )) {
									allowComment = getPost[1]["AllowComment"];
								} else {
									// By default, comments are turned off for pages
									if (getPost[1]['IsPage']) {
										allowComment = false;
									} else {
										allowComment = true;
									}
								}
							</cfscript>
						</cfsilent>
						<input class="k-checkbox" id="allowComment" name="allowComment" type="checkbox" <cfif allowComment>checked</cfif> class="normalFontWeight">
						<label for="allowComment">Allow Comments</label>
					</td>
				<cfif not getPost[1]['IsPage']>
					<!--- Promote only applies to a blog post, not a Page. Include in Feed is in the Feeds row now, as the Main feed tile (owner, 2026-12-14). --->
					<td width="25%" align="left">
						<cfsilent>
						<!--- This field may not be defined (it may be null in the database) --->
						<cfscript>
							if (structKeyExists(getPost[1], "Promoted" )) {
								promote = getPost[1]["Promoted"];
							} else {
								promote = 0;
							}
						</cfscript>
						</cfsilent>
						<input class="k-checkbox" id="promote" name="promote" type="checkbox" <cfif promote>checked</cfif> class="normalFontWeight">
						<label for="promote">Promote</label>
					</td>
				</cfif><!---<cfif not getPost[1]['IsPage']>--->
					<td width="25%" align="left">
						<cfsilent>
							<!--- This field may not be defined (it may be null in the database) --->
							<cfscript>
								if (structKeyExists(getPost[1], "Remove")) {
									remove = getPost[1]["Remove"];
								} else {
									remove = 0;
								}
							</cfscript>
						</cfsilent>
						<!--- Use the onclick event to confirm the removal if the post has not already been removed --->
						<input class="k-checkbox" id="remove" name="remove" type="checkbox" <cfif remove>checked</cfif> class="normalFontWeight" <cfif !postRemoved>onClick="confirmPostRemoval()"</cfif>>
						<label for="remove">Remove</label>
					</td>
					<!--- An empty cell for pages, since they skip the Promote cell above, so the boxes line up the same. --->
				<cfif getPost[1]['IsPage']>
					<td width="25%" align="left"></td>
				</cfif>
				</tr>
			</table>
		</td>
	  </tr>			
	<!--- Border + Tags together, so a Page (which has no tags) doesn't get an orphaned empty divider here. --->
	<cfif not getPost[1]['IsPage']>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>

	 <!-- Form content -->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="postTags">Tags:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<!--- Inline template to add a new tag. --->
			<select id="postTags" style="width: 95%"></select>
			<!--- Inline template to add a new tag. Note: the noData templates are different depending upon the widget.--->
			<script id="addTagNoData" type="text/x-kendo-tmpl">
				# var value = instance.input.val(); #
				# var id = instance.element[0].id; #
				<div>
					Tag not found.<cfif postRights.terms> Do you want to add new tag - '#: value #' ?</cfif>
				</div><cfif postRights.terms>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(49,#= kendo.htmlEncode(JSON.stringify(value)) #)" ontouchend="createAdminInterfaceWindow(49,#= kendo.htmlEncode(JSON.stringify(value)) #)" title="Make a new tag with this name">Add new item</button></cfif>
			</script>    
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<label for="postTags">Tags:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<!--- Inline template to add a new tag. --->
			<select id="postTags" style="width: 95%"></select>
			<!--- Inline template to add a new tag. Note: the noData templates are different depending upon the widget.--->
			<script id="addTagNoData" type="text/x-kendo-tmpl">
				# var value = instance.input.val(); #
				# var id = instance.element[0].id; #
				<div>
					Tag not found.<cfif postRights.terms> Do you want to add new tag - '#: value #' ?</cfif>
				</div><cfif postRights.terms>
				<br />
				 <button class="k-button" onclick="createAdminInterfaceWindow(49,#= kendo.htmlEncode(JSON.stringify(value)) #)" ontouchend="createAdminInterfaceWindow(49,#= kendo.htmlEncode(JSON.stringify(value)) #)" title="Make a new tag with this name">Add new item</button></cfif>
			</script> 
		</td>
	  </tr>
	</cfif>
	<!--- Pages have no tags. --->
	</cfif><!---<cfif not getPost[1]['IsPage']>--->
	<!--- Border + Related Posts together, so a Page (which has no related-posts concept) doesn't get an orphaned empty divider here. --->
	<cfif not getPost[1]['IsPage']>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>

	  <!-- Form content -->
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<label for="relatedPosts">Related Posts:</label>
		</td>
	   </tr>
	   <tr>
		<td class="<cfoutput>#thisContentClass#</cfoutput>" colspan="2">
			<select id="relatedPosts" style="width: 95%; font-weight: 300;"></select> 
		</td>
	  </tr>
	<cfelse><!---<cfif smallScreen>--->
	  <tr valign="middle" height="35">
		<td align="right" valign="middle" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">
			<label for="relatedPosts">Related Posts:</label>
		</td>
		<td align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<select id="relatedPosts" style="width: 100%; font-weight: 300;"></select> 
		</td>
	  </tr>	
	</cfif>
	<!--- Pages have no related-posts concept. --->
	</cfif><!---<cfif not getPost[1]['IsPage']>--->
	<!--- Feeds (2026-12-14, owner: "can we add an individual post to a feed or a group of feeds in the post editor?" and "take the
	include in feed checkbox off as long as the main feed is checked in the new ui"). A blog post's row of tiles, like Social media below:
	Main feed first, which is the post's Include in feed (Post.DisplayOnRss: the blog's RSS and Atom feeds, rss.cfm and atom.cfm, and
	nothing else), then a tile for each custom feed (Integrations > Custom feeds; models/services/CustomFeeds.cfc). The custom tiles
	start ticked from each feed's categories and tags (and Main feed: a post left out of the main feed is left out of them too) and
	follow the Categories and Tags boxes until the author changes one; then the author's picks are kept, and "Use the feed rules" brings
	the rules back. Saved with the post (savePost's postFeeds). --->
	<cfif not getPost[1]['IsPage']>
	<cfsilent>
	<cfscript>
		if (structKeyExists(getPost[1], "DisplayOnRss") and isBoolean(getPost[1]["DisplayOnRss"])) {
			displayOnRss = getPost[1]["DisplayOnRss"];
		} else {
			displayOnRss = true;
		}
		pfState = { "feeds": [], "chosen": false, "picks": {} };
		try {
			if (structKeyExists(application.blog, "customFeeds")) {
				pfState = application.blog.customFeeds.getPostState(val(getPost[1]['PostId']));
			}
		} catch (any cfcatch) {
			pfState = { "feeds": [], "chosen": false, "picks": {} };
		}
		pfTagIds = "";
		for (pfTag in (isArray(getSelectedTags ?: "") ? getSelectedTags : [])) {
			pfTagIds = listAppend(pfTagIds, pfTag['TagId']);
		}
	</cfscript>
	</cfsilent>
	<cfoutput>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="#thisColSpan#" class="#thisContentClass#"></td>
	  </tr>
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border #thisContentClass#"></td>
	  </tr>
	  <cfsavecontent variable="pfTiles">
		<div class="galaxieChoiceTiles<cfif smallScreen> pfSmall</cfif>" id="pfFeeds" role="group" aria-label="Feeds">
			<div class="shareNetworkTile pfTile pfMain" title="The blog's own feed (RSS and Atom), which has every post you leave ticked here. Social media, the fediverse and search engines have their own settings.">
				<input class="k-checkbox" id="displayOnRss" name="displayOnRss" type="checkbox"<cfif displayOnRss> checked</cfif>>
				<label for="displayOnRss"><i class="fas fa-rss shareNetworkIcon" aria-hidden="true"></i> Main feed</label>
			</div>
		<cfloop array="#pfState.feeds#" index="pfFeed">
			<div class="shareNetworkTile pfTile" data-feed="#encodeForHtmlAttribute(pfFeed.id)#" title="#encodeForHtmlAttribute(arrayLen(pfFeed.cats) or arrayLen(pfFeed.tags) ? pfFeed.name & ' takes some categories or tags only (Integrations, Custom feeds).' : pfFeed.name & ' takes every post in the main feed.')#">
				<input type="checkbox" class="k-checkbox pfPick" id="pfPick_#encodeForHtmlAttribute(pfFeed.id)#" value="#encodeForHtmlAttribute(pfFeed.id)#"<cfif pfState.chosen and structKeyExists(pfState.picks, pfFeed.id) and pfState.picks[pfFeed.id]> checked</cfif>>
				<label for="pfPick_#encodeForHtmlAttribute(pfFeed.id)#"><i class="fas fa-rss-square shareNetworkIcon" aria-hidden="true"></i> #encodeForHtml(pfFeed.name)#</label>
			</div>
		</cfloop>
			<div class="k-form-hint pfHint">
				<span id="pfWhy"></span>
				<a href="##" id="pfReset" style="display: none" title="Tick the custom feeds again from their categories and tags (Integrations, Custom feeds)">Use the feed rules</a>
			</div>
		</div>
	  </cfsavecontent>
	<cfif smallScreen>
	  <tr valign="middle">
		<td class="#thisContentClass#" colspan="2"><span class="pfLabel">Feeds:</span></td>
	  </tr>
	  <tr>
		<td class="#thisContentClass#" colspan="2">#pfTiles#</td>
	  </tr>
	<cfelse>
	  <tr valign="middle">
		<td align="right" valign="top" class="#thisContentClass# pfLabelCell" style="width: 10%"><span class="pfLabel">Feeds:</span></td>
		<td align="left" class="#thisContentClass#">#pfTiles#</td>
	  </tr>
	</cfif>
	</cfoutput>
	<style>
		/* As Social media's tiles (plugins/autopost/postEditor.cfm): one row, the note beside the tiles, under them when there's no room. */
		#pfFeeds { display: flex; flex-wrap: wrap; align-items: center; gap: 10px; max-width: 95%; margin-bottom: 6px; }
		#pfFeeds .shareNetworkTile { flex: 0 1 auto; min-width: min(11em, 100%); box-sizing: border-box; }
		#pfFeeds .pfHint { flex: 1 1 14em; margin: 0; }
		#pfFeeds.pfSmall .shareNetworkTile, #pfFeeds.pfSmall .pfHint { flex: 1 1 100%; }
		#pfFeeds .shareNetworkTile label { white-space: nowrap; overflow: hidden; text-overflow: ellipsis; min-width: 0; }
		td.pfLabelCell { padding-top: 19px; }
		.pfHint a { display: inline-block; margin-left: 4px; white-space: nowrap; }
	</style>
	<script>
	(function () {
		var box = $("#pfFeeds");
		var feeds = <cfoutput>#serializeJSON(pfState.feeds)#</cfoutput>;
		var startCategories = "<cfoutput>#encodeForJavaScript(thisSelectedCategoryIdList)#</cfoutput>";
		var startTags = "<cfoutput>#encodeForJavaScript(pfTagIds)#</cfoutput>";
		var chosen = <cfoutput>#pfState.chosen ? "true" : "false"#</cfoutput>;
		var lastTerms = null;
		function idsOf(which, start, field) {
			var picker = $(which).data("kendoMultiSelect");
			var ids = picker ? picker.value() : start.split(",");
			return $.grep($.map(ids, function (id) { return String(id !== null && typeof id === "object" ? id[field] : id); }), function (id) { return id !== "" && id !== "undefined"; });
		}
		function categories() { return idsOf("#postCategories", startCategories, "CategoryId"); }
		function tags() { return idsOf("#postTags", startTags, "TagId"); }
		function main() { return $("#displayOnRss").is(":checked"); }
		function terms() { return categories().join(",") + "|" + tags().join(",") + "|" + main(); }
		// A feed's rule: in the main feed, and one of its categories or tags (every such post when it has neither).
		function takes(feed, cats, tagIds) {
			var rule = $.map(feed.cats || [], function (id) { return String(id); });
			var tagRule = $.map(feed.tags || [], function (id) { return String(id); });
			var i;
			if (!main()) { return false; }
			if (!rule.length && !tagRule.length) { return true; }
			for (i = 0; i < cats.length; i++) { if (rule.indexOf(cats[i]) >= 0) { return true; } }
			for (i = 0; i < tagIds.length; i++) { if (tagRule.indexOf(tagIds[i]) >= 0) { return true; } }
			return false;
		}
		function tell() {
			var words;
			if (!feeds.length) {
				words = main() ? "In the blog's feed (RSS and Atom). Untick to leave this post out of it." : "Left out of the blog's feed (RSS and Atom).";
			} else if (chosen) {
				words = "Your own picks for the custom feeds.";
			} else if (!main()) {
				words = "Left out of the blog's feed, so out of the custom feeds too, unless you tick one.";
			} else {
				words = "Custom feeds ticked from their categories and tags; change them for this post if you like.";
			}
			$("#pfWhy").text(words);
			$("#pfReset").toggle(chosen && feeds.length > 0);
		}
		function useRules() {
			var cats = categories(), tagIds = tags();
			lastTerms = terms();
			$.each(feeds, function (i, feed) { box.find('.pfPick[value="' + feed.id + '"]').prop("checked", takes(feed, cats, tagIds)); });
		}
		function follow() { if (!chosen && terms() !== lastTerms) { useRules(); } tell(); }
		box.on("change", ".pfPick", function () { chosen = true; tell(); });
		$("#displayOnRss").on("change", function () { follow(); });
		$("#pfReset").on("click", function (e) { e.preventDefault(); chosen = false; useRules(); tell(); });
		$.each(["#postCategories", "#postTags"], function (i, which) {
			var tries = 0;
			(function bind() {
				var picker = $(which).data("kendoMultiSelect");
				if (picker) { picker.bind("change", function () { setTimeout(follow, 0); }); } else if (tries++ < 50 && $(which).length) { setTimeout(bind, 200); }
			})();
		});
		// "Feeds:" lines up with the middle of the first row of tiles.
		function alignLabel() {
			var cell = $("td.pfLabelCell"), label = cell.find(".pfLabel")[0], tile = box.find(".pfTile")[0];
			if (!label || !tile || !tile.offsetHeight) { return; }
			var t = tile.getBoundingClientRect(), l = label.getBoundingClientRect();
			var shift = Math.round((t.top + t.height / 2) - (l.top + l.height / 2));
			if (Math.abs(shift) > 1) { cell.css("padding-top", Math.max(0, parseFloat(cell.css("padding-top")) + shift) + "px"); }
		}
		var watch = setInterval(function () {
			if (!document.body.contains(box[0])) { clearInterval(watch); return; }
			if (!chosen && terms() !== lastTerms) { useRules(); tell(); }
			alignLabel();
		}, 700);
		alignLabel();
		if (!chosen) { useRules(); }
		tell();
		// Read by postDetails() when the post is saved.
		window.galaxiePostFeeds = function () {
			var picks = {};
			box.find(".pfPick").each(function () { picks[this.value] = this.checked; });
			return JSON.stringify({ chosen: chosen, feeds: picks });
		};
	})();
	</script>
	<cfelse>
	<cfset displayOnRss = false>
	</cfif>
	<!--- Plugins' sections (2026-12-13, models/services/Plugins.cfc getPostEditorSections): each plugin that is on and has a postEditor.cfm
	writes its own rows here, eg. Auto-post's "Post to social media" tiles. It finds plugin (its PluginContext), postEditorPost ({ id,
	isPage, released, categoryIds }), thisContentClass and thisColSpan (it moves thisContentClass on for each row it adds, so the colors
	keep alternating), smallScreen and csrfToken. A section that fails is left out and logged; the window still opens. --->
	<cfscript>
		postEditorSections = [];
		try {
			postEditorSections = application.blog.plugins.getPostEditorSections();
		} catch (any cfcatch) {
			postEditorSections = [];
		}
		postEditorTagIds = "";
		for (postEditorTag in (isArray(getSelectedTags ?: "") ? getSelectedTags : [])) {
			postEditorTagIds = listAppend(postEditorTagIds, postEditorTag['TagId']);
		}
		postEditorPost = { "id": val(getPost[1]['PostId']), "isPage": isBoolean(getPost[1]['IsPage']) and getPost[1]['IsPage'],
			"released": isBoolean(getPost[1]['Released']) and getPost[1]['Released'], "categoryIds": thisSelectedCategoryIdList, "tagIds": postEditorTagIds };
	</cfscript>
	<cfloop array="#postEditorSections#" index="postEditorSection">
		<cfset postEditorClassBefore = thisContentClass>
		<cftry>
			<cfsavecontent variable="postEditorSectionHtml"><cfset plugin = postEditorSection.context><cfinclude template="../../plugins/#postEditorSection.name#/postEditor.cfm"></cfsavecontent>
			<cfoutput>#postEditorSectionHtml#</cfoutput>
			<cfcatch type="any">
				<cfset thisContentClass = postEditorClassBefore>
				<cflog file="galaxiePlugins" type="error" text="#(request.galaxieLogSite ?: '')##postEditorSection.name# postEditor.cfm (post #getPost[1]['PostId']#): #cfcatch.message#">
			</cfcatch>
		</cftry>
	</cfloop>
	  <!-- Border -->
	  <tr height="2px">
		  <td align="left" valign="top" colspan="<cfoutput>#thisColSpan#</cfoutput>" class="<cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <cfsilent>
	  <!--- Set the class for alternating rows. --->
	  <!---After the first row, the content class should be the current class. --->
	  <cfset thisContentClass = HtmlUtilsObj.getKendoClass(thisContentClass)>
	  </cfsilent>
	  <tr height="2px">
		  <td align="left" valign="top" colspan="2" class="border <cfoutput>#thisContentClass#</cfoutput>"></td>
	  </tr>
	  <!-- Form content -->
	  <tr valign="middle">
		<td height="25" valign="bottom" align="right" class="<cfoutput>#thisContentClass#</cfoutput>" style="width: 10%">&nbsp;</td>
		<td height="25" valign="bottom" align="left" class="<cfoutput>#thisContentClass#</cfoutput>">
			<button id="postDetailSubmit" name="postDetailSubmit" class="k-button k-primary" type="button">Submit</button>
		</td>
	  </tr>
	  <!--- Notes (2026-10-22): a private note on this post or page, at the bottom of the window. --->
	  <cfscript>
		blockClass = thisContentClass;
		notesKind = "post";
		notesItemId = getPost[1]['PostId'];
		notesPlainLabel = true;
	  </cfscript><cfinclude template="adminNotes.cfm">
	</table>
	</form>

<!--- Event as a Post Type (2026-10-16). Choosing Event opens the event window (99) when the post has no event yet; Event details
opens it again. Leaving Event takes the event details off the post after asking - refused while someone has paid for a place
(ProxyController deleteEvent), so they are cancelled and refunded first. The event window reports saves and removals
(galaxieEventSaved / galaxieEventRemoved) so this row stays current. --->
<script>
	$(function() {
		var postId = <cfoutput>#getPost[1]['PostId']#</cfoutput>;
		var isEvent = <cfoutput>#postIsEvent ? "true" : "false"#</cfoutput>;
		var isBooking = <cfoutput>#postIsBooking ? "true" : "false"#</cfoutput>;
		var isShop = <cfoutput>#postIsShop ? "true" : "false"#</cfoutput>;

		function chosenType() { return $("input[name=postType]:checked").val(); }
		function refreshEventRow() {
			$(".postEventRow").toggle(chosenType() === "event");
			$(".postBookingRow").toggle(chosenType() === "booking");
			$(".postShopRow").toggle(chosenType() === "shop");
			$("tr.postEventRow").toggle(chosenType() === "event" && isEvent);
			if (window.galaxiePostLayoutRowSync) { window.galaxiePostLayoutRowSync(); }
		}
		<!--- The card as visitors see it, from the server (ProxyController getEventCardPreview). --->
		function refreshEventPreview() {
			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Events.cfc?method=getEventCardPreview",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId },
				dataType: "json",
				success: function(result) { if (result && result.success) { $("#postEventPreview").html(result.html); refreshEventRow(); } }
			});
		}
		function setType(value) { $("input[name=postType][value=" + value + "]").prop("checked", true); refreshEventRow(); }

		$("#postEventDetails").on("click", function() { createAdminInterfaceWindow(99, postId); });
		$("#postBookingDetails").on("click", function() { createAdminInterfaceWindow(104, postId); });
		$("#postShopDetails").on("click", function() { createAdminInterfaceWindow(116, postId); });

		<!--- The hero and cover block (heroCoverBlock.cfm) has its own summary line since 11-02; the windows that called this after saving
		(the moving hero, Hero text, Scene) now reload the whole block. --->
		window.galaxieHeroSummaryRefresh = function () { reloadEnclosureThumbnailPreview(postId); };

		<!--- Layout (2026-11-08): the buttons always show what the post really is (heroCoverBlock.cfm sets them each time it draws), so a
		choice goes back until it's done: a scene is on the post once it's picked and saved, and off once that's confirmed. --->
		function showRealLayout() { $("input[name=postLayout][value=" + (window.galaxiePostSceneOn ? "scene" : "standard") + "]").prop("checked", true); }
		<!--- What taking the scene off leaves: the saved hero, or, with no hero and nothing in the editor (saved or not), an empty post. --->
		function sceneOffNote() {
			var noun = "<cfoutput>#getPost[1]['IsPage'] ? "page" : "post"#</cfoutput>";
			if (window.galaxiePostHeroUnder && window.galaxiePostHeroUnder !== "none") { return " The hero saved on this " + noun + " will show again."; }
			var editor = tinymce.get("<cfoutput>#selectorName#</cfoutput>");
			if (!editor) { return ""; }
			var html = editor.getContent();
			var hasMedia = /<(img|iframe|video|audio|object|embed)\b/i.test(html);
			var hasText = $.trim(html.replace(/<[^>]*>/g, "").replace(/&nbsp;/g, " ")).length > 0;
			return hasMedia || hasText ? "" : " This " + noun + " has no text and no hero, so it will be empty.";
		}
		window.galaxieTakeSceneOff = function () {
			showRealLayout();
			galaxieConfirm("Take the scene off this <cfoutput>#getPost[1]['IsPage'] ? "page" : "post"#</cfoutput>?", "The scene stays in your Scenes library, so you can use it again." + sceneOffNote(), function () {
				jQuery.ajax({
					type: "post",
					url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc?method=setPostScene",
					data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId, alias: "" },
					dataType: "json",
					success: function (result) {
						if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) {} }
						if (result && result.success) { window.galaxieHeroSummaryRefresh(); }
					},
					error: function (jqXHR) { if (jqXHR.status === 403) { createLoginWindow(); } }
				});
			});
		};
		function chooseScene() {
			showRealLayout();
			var kind = window.galaxiePostHeroKind || "none";
			if (kind === "none") { createAdminInterfaceWindow(108, postId); return; }
			var said = kind === "movingHero" ? "The scene takes the place of the moving hero. You can make a moving hero again later." : "The scene shows instead of the hero. The hero stays saved, so taking the scene off brings it back.";
			galaxieConfirm("Use a scrolling scene?", said, function () { createAdminInterfaceWindow(108, postId); });
		}
		$("input[name=postLayout]").on("change", function () {
			if ($(this).val() === "scene") { if (!window.galaxiePostSceneOn) { chooseScene(); } }
			else if (window.galaxiePostSceneOn) { window.galaxieTakeSceneOff(); }
		});

		$("input[name=postType]").on("change", function() {
			var chosen = $(this).val();
			<!--- Shop (2026-10-21): a shop page is a page with products under its text, like a booking page. Choosing it opens the
			shop page window; leaving it takes the products off after asking (the page and its text stay). --->
			if (chosen === "shop") {
				refreshEventRow();
				if (!isShop) {
					$("#postShopSummary").text("Not set up yet: choose what it shows.");
					createAdminInterfaceWindow(116, postId);
				}
				return;
			}
			if (isShop) {
				$.when(kendo.ui.ExtYesNoDialog.show({ title: "Take the products off?", message: "This page stops being a shop page: the products come off. The page and its text stay.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
					if (answer['button'] !== 'Yes') { setType("shop"); return; }
					jQuery.ajax({
						type: "post",
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Shop.cfc?method=removeShopPage",
						data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId },
						dataType: "json",
						success: function(result) {
							if (typeof result === "string") { try { result = JSON.parse(result); } catch (e) {} }
							if (result && result.success) { isShop = false; $("#postShopSummary").text(""); setType(chosen); $("input[name=postType][value=" + chosen + "]").trigger("change"); } else { setType("shop"); }
						},
						error: function(jqXHR) { setType("shop"); if (jqXHR.status === 403) { createLoginWindow(); } }
					});
				});
				return;
			}
			<!--- Booking (2026-10-17): a booking page is a page with a booking form. Choosing it opens the booking page window;
			leaving it takes the form off after asking (the page and its text stay). --->
			if (chosen === "booking") {
				refreshEventRow();
				if (!isBooking) {
					$("#postBookingSummary").text("Not set up yet: choose what it offers.");
					createAdminInterfaceWindow(104, postId);
				}
				return;
			}
			if (isBooking) {
				$.when(kendo.ui.ExtYesNoDialog.show({ title: "Take the booking form off?", message: "This page stops being a booking page: the booking form comes off. The page and its text stay.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
					if (answer['button'] !== 'Yes') { setType("booking"); return; }
					jQuery.ajax({
						type: "post",
						url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Bookings.cfc?method=removeBookingPage",
						data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId },
						dataType: "json",
						success: function(result) {
							if (result && result.success) { isBooking = false; $("#postBookingSummary").text(""); setType(chosen); } else { setType("booking"); }
						},
						error: function(jqXHR) { setType("booking"); if (jqXHR.status === 403) { createLoginWindow(); } }
					});
				});
				return;
			}
			if (chosen === "event") {
				refreshEventRow();
				if (!isEvent) {
					$("#postEventSummary").text("Not set up yet: add the date, time and place.");
					createAdminInterfaceWindow(99, postId);
				}
				return;
			}
			if (!isEvent) { refreshEventRow(); return; }
			<!--- Leaving Event takes the event details off the post: ask first. --->
			jQuery.ajax({
				type: "post",
				url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Events.cfc?method=deleteEvent",
				data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId, checkOnly: true },
				dataType: "json",
				success: function(check) {
					if (check && check.paid > 0) {
						setType("event");
						$.when(kendo.ui.ExtYesNoDialog.show({ title: "People have paid", message: check.paid + (check.paid === 1 ? " person has" : " people have") + " paid for a place, so the event can't be removed yet. Cancel and refund them first with Cancel all and refund. Open the sign-ups now?", icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
							if (answer['button'] === 'Yes') { createAdminInterfaceWindow(100, postId); }
						});
						return;
					}
					var who = (check && check.signups > 0) ? " " + check.signups + (check.signups === 1 ? " person is" : " people are") + " signed up and won't be told; cancel their places first if they should be." : "";
					$.when(kendo.ui.ExtYesNoDialog.show({ title: "Remove the event?", message: "This takes the event details off the post: the date, time, place and sign-ups." + who + " The post itself stays.", icon: "k-ext-question", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" })).done(function(answer) {
						if (answer['button'] !== 'Yes') { setType("event"); return; }
						jQuery.ajax({
							type: "post",
							url: "<cfoutput>#application.baseUrl#</cfoutput>/api/Events.cfc?method=deleteEvent",
							data: { csrfToken: "<cfoutput>#csrfToken#</cfoutput>", postId: postId },
							dataType: "json",
							success: function(result) {
								if (result && result.success) {
									isEvent = false;
									$("#postEventSummary").text("");
									setType(chosen);
									$("#postEventPreview").empty();
								} else {
									setType("event");
									kendo.ui.ExtAlertDialog.show({ title: "The event stays", message: $("<div>").text((result && result.errorMessage) || "The event could not be removed.").html(), icon: "k-ext-warning", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" });
								}
							},
							error: function(jqXHR) { setType("event"); if (jqXHR.status === 403) { createLoginWindow(); } }
						});
					});
				},
				error: function(jqXHR) { setType("event"); if (jqXHR.status === 403) { createLoginWindow(); } }
			});
		});

		<!--- The event window (99) reports saves and removals. --->
		$(document).off("galaxieEventSaved.postEditor").on("galaxieEventSaved.postEditor", function(e, info) {
			if (!info || info.postId != postId) { return; }
			isEvent = true;
			$("#postEventSummary").text(info.when || "");
			setType("event");
			refreshEventPreview();
		});
		$(document).off("galaxieEventRemoved.postEditor").on("galaxieEventRemoved.postEditor", function(e, info) {
			if (!info || info.postId != postId) { return; }
			isEvent = false;
			$("#postEventSummary").text("");
			setType("blogPost");
			$("#postEventPreview").empty();
		});

		<!--- The shop page window (116) reports saves and removals. --->
		$(document).off("galaxieShopPageSaved.postEditor").on("galaxieShopPageSaved.postEditor", function(e, info) {
			if (!info || info.postId != postId) { return; }
			isShop = true;
			$("#postShopSummary").text(info.label || "");
			setType("shop");
		});
		$(document).off("galaxieShopPageRemoved.postEditor").on("galaxieShopPageRemoved.postEditor", function(e, info) {
			if (!info || info.postId != postId) { return; }
			isShop = false;
			$("#postShopSummary").text("");
			setType("page");
		});

		<!--- The booking page window (104) reports saves and removals. --->
		$(document).off("galaxieBookingPageSaved.postEditor").on("galaxieBookingPageSaved.postEditor", function(e, info) {
			if (!info || info.postId != postId) { return; }
			isBooking = true;
			$("#postBookingSummary").text(info.label || "");
			setType("booking");
		});
		$(document).off("galaxieBookingPageRemoved.postEditor").on("galaxieBookingPageRemoved.postEditor", function(e, info) {
			if (!info || info.postId != postId) { return; }
			isBooking = false;
			$("#postBookingSummary").text("");
			setType("page");
		});

		refreshEventRow();
	});
</script>

<!--- Autosave (2026-11-18, owner). A crash copy of the title, description and the editor's content, never a revision and never the live
post. Two copies: in the browser (localStorage) two seconds after typing stops, and on the server (ProxyController autosavePost,
PostAutosave.cfc) every 30 seconds when it changed, when this window closes, and when the browser tab closes. Save and Delete throw both
away. When the window opens with a copy that differs from the post, the bar at the top offers to restore it or throw it away. Not
TinyMCE's autosave plugin: that keeps one copy per page address and editor, and every Edit Post window is on /admin/ with the same
editor, so all posts shared one copy; it also only kept the editor's content. --->
<script src="<cfoutput>#application.baseUrl#</cfoutput>/assets/js/galaxieDiff.js?v=20261118"></script>
<script>
(function () {
	var postId = <cfoutput>#val(getPost[1]['PostId'])#</cfoutput>;
	var selector = "<cfoutput>#selectorName#</cfoutput>";
	var csrf = "<cfoutput>#csrfToken#</cfoutput>";
	var proxy = "<cfoutput>#application.baseUrl#</cfoutput>/api/Posts.cfc";
	var storeKey = "galaxieAutosave:" + location.host + "<cfoutput>#application.baseUrl#</cfoutput>:" + postId + ":<cfoutput>#postAutosaveUserId#</cfoutput>";
	var fromServer = null;
	<cfif len(postAutosaveB64)>try { fromServer = JSON.parse(decodeURIComponent(escape(atob("<cfoutput>#postAutosaveB64#</cfoutput>")))); } catch (e) {}</cfif>
	var baseline = null, lastLocal = "", lastServer = "", finished = false, serverTimer = null, localTimer = null;

	function readLocal() { try { var s = localStorage.getItem(storeKey); return s ? JSON.parse(s) : null; } catch (e) { return null; } }
	function writeLocal(c) { try { localStorage.setItem(storeKey, JSON.stringify(c)); } catch (e) {} }
	function clearLocal() { try { localStorage.removeItem(storeKey); } catch (e) {} }
	function editor() { return window.tinymce ? tinymce.get(selector) : null; }
	function current() { var ed = editor(); return { title: $("#title").val() || "", description: $("#description").val() || "", body: ed ? ed.getContent() : "" }; }
	function sig(c) { return c ? (c.title || "") + "\u0001" + (c.description || "") + "\u0001" + (c.body || "") : ""; }
	function alive() { return !finished && $("#postDetails").length && $("#postId").val() == postId; }
	function discardServer() {
		lastServer = "";
		$.ajax({ type: "post", url: proxy + "?method=discardPostAutosave", data: { csrfToken: csrf, postId: postId }, dataType: "json" });
	}

	<!--- The browser copy: only while the post differs from what was loaded. --->
	function saveLocalNow() {
		if (!alive() || !baseline) { return; }
		var c = current(), s = sig(c);
		if (s === sig(baseline)) {
			if (lastLocal) { clearLocal(); lastLocal = ""; setStatus(""); }
			if (lastServer) { discardServer(); }
			return;
		}
		if (s === lastLocal) { return; }
		lastLocal = s;
		c.clientStamp = Date.now();
		writeLocal(c);
		setStatus("Autosaved " + timeText());
	}
	function changed() { clearTimeout(localTimer); localTimer = setTimeout(saveLocalNow, 2000); }

	<!--- The autosave note (owner, 2026-11-18): small grey text in the window's title bar, which is always in view, after the title. --->
	function setStatus(text) {
		var win = $("#postDetailWindow").data("kendoWindow");
		if (!win) { return; }
		var bar = win.wrapper.find(".k-window-titlebar").first(), note = bar.find(".galaxieAutosaveNote");
		if (!text) { note.remove(); return; }
		if (!note.length) {
			note = $('<span class="galaxieAutosaveNote" style="font-weight: normal; font-size: 0.8em; opacity: 0.75; margin-left: 12px; white-space: nowrap;"></span>');
			bar.find(".k-window-title").first().after(note);
		}
		note.stop(true, true).hide().text(text).fadeIn(400);
	}
	function timeText() { return new Date().toLocaleTimeString([], { hour: "numeric", minute: "2-digit" }); }

	<!--- The server copy: the browser copy, when it changed since the last one sent. beacon: the tab is closing. --->
	function saveServer(beacon) {
		if (!alive() || !baseline) { return; }
		clearTimeout(localTimer);
		saveLocalNow();
		var c = readLocal();
		if (!c || !lastLocal) { return; }
		var s = sig(c);
		if (s === lastServer) { return; }
		var data = { csrfToken: csrf, postId: postId, title: bypassScriptProtection(c.title), description: bypassScriptProtection(c.description), body: bypassScriptProtection(c.body), clientStamp: c.clientStamp };
		if (beacon && navigator.sendBeacon) {
			var f = new FormData();
			for (var k in data) { f.append(k, data[k]); }
			navigator.sendBeacon(proxy + "?method=autosavePost", f);
			lastServer = s;
			return;
		}
		<!--- Signed out (403): the browser copy is still there, and the next try sends it. --->
		$.ajax({ type: "post", url: proxy + "?method=autosavePost", data: data, dataType: "json" })
			.done(function (r) {
				if (typeof r === "string") { try { r = JSON.parse(r); } catch (e) {} }
				if (r && r.success) { lastServer = s; setStatus("Autosaved " + timeText()); }
				else { setStatus("Autosaved in this browser only " + timeText()); }
			})
			.fail(function () { setStatus("Autosaved in this browser only " + timeText()); });
	}

	function stop() {
		clearInterval(serverTimer);
		clearTimeout(localTimer);
		$(window).off("beforeunload.galaxieAutosave");
	}
	<!--- Saved or deleted: both copies go. --->
	window.galaxiePostAutosaveDone = function () {
		finished = true;
		stop();
		clearLocal();
	};

	function whenText(stamp) {
		var d = new Date(stamp || Date.now());
		return d.toLocaleString([], { month: "short", day: "numeric", hour: "numeric", minute: "2-digit" });
	}
	function showBar(c) {
		$("#postAutosaveText").empty()
			.append(document.createTextNode("You have changes from " + whenText(c.clientStamp) + " that weren't saved. "))
			.append($('<a href="javascript:void(0);" style="white-space: nowrap;">Restore them</a>').on("click", function () { restore(c); }))
			.append(document.createTextNode(", "))
			.append($('<a href="javascript:void(0);" style="white-space: nowrap;">throw them away</a>').on("click", throwAway))
			.append(document.createTextNode(", or "))
			.append($('<a href="javascript:void(0);" style="white-space: nowrap;">see what changed</a>').on("click", function () {
				var box = $("#postAutosaveCompare");
				if (box.is(":visible")) { box.hide(); return; }
				galaxieDiff.show(box, baseline, c, "the saved " + (<cfoutput>#getPost[1]['IsPage'] ? "true" : "false"#</cfoutput> ? "page" : "post"), "your changes from " + whenText(c.clientStamp));
			}))
			.append(document.createTextNode("."));
		$("#postAutosaveBar").show();
	}
	function restore(c) {
		$("#postAutosaveCompare").hide();
		var ed = editor();
		if (ed) { ed.setContent(c.body || ""); }
		$("#title").val(c.title || "");
		$("#description").val(c.description || "");
		lastLocal = sig(c);
		writeLocal({ title: c.title, description: c.description, body: c.body, clientStamp: c.clientStamp || Date.now() });
		$("#postAutosaveText").text("Restored. Press Save to keep them.");
		setStatus("Restored, not saved yet");
	}
	function throwAway() {
		$("#postAutosaveCompare").hide();
		clearLocal();
		lastLocal = "";
		discardServer();
		$("#postAutosaveBar").hide();
	}

	<!--- Revision history's Restore (2026-11-18, window 130): an older copy's title, description and text go in the editor, unsaved. --->
	window.galaxiePostHasUnsavedChanges = function () { return !!baseline && alive() && sig(current()) !== sig(baseline); };
	window.galaxieRestoreRevision = function (r) {
		var ed = editor();
		if (!ed || !alive()) { return; }
		ed.setContent(r.body || "");
		$("#title").val(r.title || "");
		$("#description").val(r.description || "");
		$("#restoredFrom").val(r.when || "1");
		$("#postAutosaveText").text("The copy from " + r.when + " is in the editor. Press Submit to keep it; until then nothing has changed.");
		$("#postAutosaveBar").show();
		changed();
		setStatus("Restored, not saved yet");
	};

	function start() {
		if (!alive()) { return; }
		baseline = current();
		<!--- The newer of the two copies, if it differs from the post. --->
		var local = readLocal();
		var found = (local && fromServer) ? ((local.clientStamp || 0) >= (fromServer.clientStamp || 0) ? local : fromServer) : (local || fromServer);
		if (fromServer) { lastServer = sig(fromServer); }
		if (found && sig(found) !== sig(baseline)) {
			showBar(found);
		} else if (found) {
			clearLocal();
			if (fromServer) { discardServer(); }
		}
		var ed = editor();
		ed.on("input change undo redo keyup ExecCommand SetContent", changed);
		$("#title, #description").off(".galaxieAutosave").on("input.galaxieAutosave change.galaxieAutosave", changed);
		serverTimer = setInterval(function () { if (!$("#postDetails").length) { stop(); return; } saveServer(false); }, 30000);
		var win = $("#postDetailWindow").data("kendoWindow");
		if (win) { win.bind("close", function () { saveServer(false); stop(); }); }
		$(window).off("beforeunload.galaxieAutosave").on("beforeunload.galaxieAutosave", function () { saveServer(true); });
		<!--- Restore was pressed while this window was closed: put that copy in now. --->
		if (window.galaxiePendingRevision && window.galaxiePendingRevision.postId == postId) {
			var pending = window.galaxiePendingRevision.data;
			window.galaxiePendingRevision = null;
			$("#postAutosaveBar").hide();
			window.galaxieRestoreRevision(pending);
		}
	}

	<!--- Wait for the editor to load the post. --->
	var tries = 0;
	var wait = setInterval(function () {
		var ed = editor();
		if (ed && ed.initialized) { clearInterval(wait); setTimeout(start, 500); }
		else if (++tries > 150 || !$("#postDetails").length) { clearInterval(wait); }
	}, 200);
})();
</script>
