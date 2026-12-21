	<!--- Get the comment --->
	<cfset getComment = application.blog.comments.getComment(URL.optArgs)>
	<!--- Where the comment is on its post; empty when visitors can't see it (2026-12-21). --->
	<cfset commentShownLink = application.blog.comments.getShownLink(getComment[1])>
	<!---<cfdump var="#getComment#">--->		
	
	<!---********************* Comment Detail editor *********************--->
	<!--- Set the common vars for tinymce. --->
	<cfsilent>
	<!---	We are using a new identifier every time in order to get the editors to work (see notes in other areas) and we are using cookies to store the last selector name and to eliminate stale editors and clean up the editor list --->
	<cfscript>
		selectorId = "commentEditor";
		editorHeight = "300";
		// This string is used by the tiny mce editor to handle image uploads
		imageHandlerUrl = application.baseUrl & "/api/Media.cfc?method=uploadImage&mediaProcessType=comment&mediaType=image&postId=" & getComment[1]['PostId'] & "&commentId=" & URL.optArgs & "&selectorId=" & selectorId & "&csrfToken=" & csrfToken;
		contentVar = getComment[1]["Comment"];
		imageMediaIdField = "imageMediaId";
		imageClass = "entryImage";
		if (session.isMobile) {
			toolbarString = "undo redo | bold italic | link | image media fancyBoxGallery";
		} else {
			toolbarString = "insertfile undo redo | styleselect | bold italic | alignleft aligncenter alignright alignjustify | bullist numlist outdent indent | link | image editimage fancyBoxGallery | media | map mapRouting";
		}
		includeGallery = true;
	</cfscript>
	</cfsilent>
	<!--- Include the tinymce js template --->
	<cfinclude template="#application.baseUrl#/includes/templates/js/tinyMce.cfm">
		
	<form id="commentDetails" data-role="validator">
	  <!--- Pass the csrfToken --->
	  <input type="hidden" name="csrfToken" id="csrfToken" value="<cfoutput>#csrfToken#</cfoutput>" />
	  <input type="hidden" name="postId" id="postId" value="<cfoutput>#getComment[1]['PostId']#</cfoutput>" />
	  <input type="hidden" name="commentId" id="commentId" value="<cfoutput>#URL.optArgs#</cfoutput>" />
	  <input type="hidden" name="imageMediaId" id="imageMediaId" value="" />
	<cfsilent>		
	<!--- //************************************************************************************************
			Mobile comment details
	//**************************************************************************************************--->
	</cfsilent>
	<!--- Block look (2026-10-15): see table.adminBlocks in includes/templates/blogContentCss.cfm. --->
	<cfset blockClass = HtmlUtilsObj.getKendoClass('')>
	<cfif session.isMobile>
		<cfoutput>
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		  <tr><td colspan="2" class="#blockClass#"><label for="post">Post</label></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<input type="text" id="post" name="post" value="#getComment[1]['PostTitle']#" class="k-textbox" style="width: 95%" disabled />
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><label for="commentPosted">Date Posted</label></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<input type="text" id="commentPosted" name="commentPosted" value="#dateTimeFormat(getComment[1]['DatePosted'], "medium")#" class="k-textbox" style="width: 95%" disabled/>
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Commenter</h4></td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><label for="commenter">Name</label></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<input type="text" id="commenter" name="commenter" value="#getComment[1]['CommenterFullName']#" class="k-textbox" style="width: 95%" required />
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><label for="commenterEmail">Email</label></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<input type="email" id="commenterEmail" name="commenterEmail" value="#getComment[1]['CommenterEmail']#" class="k-textbox" style="width: 95%" placeholder="e.g. myname@example.net" required data-email-msg="Email is not valid" />
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><label for="commenterWebsite">Website</label></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<input type="url" id="commenterWebsite" name="commenterWebsite" value="#getComment[1]['CommenterWebsite']#" class="k-textbox" style="width: 95%" />
				<div class="k-form-hint">Optional</div>
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><label for="#selectorName#">Comment</label></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<input type="text" id="#selectorName#" name="#selectorName#" style="width:95%" />
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Status</h4></td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<cfsilent>
					<!--- This field may not be defined (it may be null in the database) --->
					<cfscript>
						if (structKeyExists(getComment[1], "Approved" )) {
							approved = getComment[1]["Approved"];
						} else {
							approved = 0;
						}
					</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="approved" name="approved" type="checkbox" <cfif approved>checked</cfif>>
				<label for="approved">Approved</label>
				<div class="k-form-hint">Shown on the blog.</div>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<cfsilent>
					<!--- This field may not be defined (it may be null in the database) --->
					<cfscript>
						if (structKeyExists(getComment[1], "Remove")) {
							remove = getComment[1]["Remove"];
						} else {
							remove = 0;
						}
					</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="remove" name="remove" type="checkbox" <cfif remove>checked</cfif>>
				<label for="remove">Remove</label>
				<div class="k-form-hint">Deletes this comment when you submit.</div>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<cfsilent>
					<!--- This field may not be defined (it may be null in the database) --->
					<cfscript>
						if (structKeyExists(getComment[1], "Spam" )) {
							spam = getComment[1]["Spam"];
						} else {
							spam = 0;
						}
					</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="spam" name="spam" type="checkbox" <cfif spam>checked</cfif>>
				<label for="spam">Spam</label>
				<div class="k-form-hint">Removes every comment by this commenter.</div>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<cfsilent>
				<!--- This field may not be defined (it may be null in the database) --->
				<cfscript>
					if (structKeyExists(getComment[1], "Subscribe" )) {
						subscribe = getComment[1]["Subscribe"];
					} else {
						subscribe = 0;
					}
				</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="subscribe" name="subscribe" type="checkbox" <cfif subscribe>checked</cfif>>
				<label for="subscribe">Subscribed</label>
				<div class="k-form-hint">Emailed when new comments are posted.</div>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<cfsilent>
				<!--- This field may not be defined (it may be null in the database) --->
				<cfscript>
					if (structKeyExists(getComment[1], "Moderated" )) {
						moderated = getComment[1]["Moderated"];
					} else {
						moderated = 0;
					}
				</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="moderated" name="moderated" type="checkbox" <cfif moderated>checked</cfif>>
				<label for="moderated">Moderated</label>
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td colspan="2" class="#blockClass#">
				<button id="commentDetailSubmit" class="k-button k-primary" type="button">Submit</button>
				<!--- Reply (2026-11-07): answer this comment in its own window (126). --->
				<button class="k-button" type="button" onclick="createAdminInterfaceWindow(126, <cfoutput>#val(URL.optArgs)#</cfoutput>);">Reply</button>
				<!--- The comment itself, on its post (2026-12-21, owner). --->
				<cfif len(commentShownLink)><a class="k-button" href="#encodeForHtmlAttribute(commentShownLink)#" target="_blank" rel="noopener" title="See this comment on its post, in a new tab"><i class="fas fa-external-link-alt" style="margin-right: 7px"></i>Open on the post</a><cfelse><span class="k-form-hint">Not showing on the post: it isn't approved, or its post isn't showing it.</span></cfif>
			</td>
		  </tr>
		</table>
		</cfoutput>
	<cfelse>
	<!--- //************************************************************************************************
			Desktop comment details
	//**************************************************************************************************--->
		<cfoutput>
		<table align="center" class="k-content adminBlocks" width="100%" cellpadding="5" cellspacing="0" border="0" style="table-layout: fixed">
		<colgroup><col style="width: 20%"><col></colgroup>
		  <tr>
			<td class="#blockClass#" align="right"><label for="post">Post:</label></td>
			<td class="#blockClass#">
				<input type="text" id="post" name="post" value="#getComment[1]['PostTitle']#" class="k-textbox" style="width: 95%" disabled />
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commentPosted">Date Posted:</label></td>
			<td class="#blockClass#">
				<input type="text" id="commentPosted" name="commentPosted" value="#dateTimeFormat(getComment[1]['DatePosted'], "medium")#" class="k-textbox" style="width: 45%" disabled/>
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Commenter</h4></td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commenter">Name:</label></td>
			<td class="#blockClass#">
				<input type="text" id="commenter" name="commenter" value="#getComment[1]['CommenterFullName']#" class="k-textbox" style="width: 66%" required />
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commenterEmail">Email:</label></td>
			<td class="#blockClass#">
				<input type="email" id="commenterEmail" name="commenterEmail" value="#getComment[1]['CommenterEmail']#" class="k-textbox" style="width: 66%" placeholder="e.g. myname@example.net" required data-email-msg="Email is not valid" />
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="commenterWebsite">Website:</label></td>
			<td class="#blockClass#">
				<input type="url" id="commenterWebsite" name="commenterWebsite" value="#getComment[1]['CommenterWebsite']#" class="k-textbox" style="width: 66%" />
				<span class="k-form-hint">Optional</span>
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <!--- Preview --->
		  <tr>
			<td class="#blockClass#" align="right"><div id="dynamicGalleryLabel"></div></td>
			<td class="#blockClass#"><div id="dynamicGalleryInputFields" name="dynamicGalleryInputFields"></div></td>
		  </tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="#selectorName#">Comment:</label></td>
			<td class="#blockClass#">
				<input type="text" id="#selectorName#" name="#selectorName#" style="width:95%" />
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr><td colspan="2" class="#blockClass#"><h4 class="adminBlockHeading">Status</h4></td></tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="approved">Approved:</label></td>
			<td class="#blockClass#">
				<cfsilent>
					<!--- This field may not be defined (it may be null in the database) --->
					<cfscript>
						if (structKeyExists(getComment[1], "Approved" )) {
							approved = getComment[1]["Approved"];
						} else {
							approved = 0;
						}
					</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="approved" name="approved" type="checkbox" <cfif approved>checked</cfif>>
				<span class="k-form-hint">Shown on the blog.</span>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="remove">Remove:</label></td>
			<td class="#blockClass#">
				<cfsilent>
					<!--- This field may not be defined (it may be null in the database) --->
					<cfscript>
						if (structKeyExists(getComment[1], "Remove")) {
							remove = getComment[1]["Remove"];
						} else {
							remove = 0;
						}
					</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="remove" name="remove" type="checkbox" <cfif remove>checked</cfif>>
				<span class="k-form-hint">Deletes this comment when you submit.</span>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="spam">Spam:</label></td>
			<td class="#blockClass#">
				<cfsilent>
					<!--- This field may not be defined (it may be null in the database) --->
					<cfscript>
						if (structKeyExists(getComment[1], "Spam" )) {
							spam = getComment[1]["Spam"];
						} else {
							spam = 0;
						}
					</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="spam" name="spam" type="checkbox" <cfif spam>checked</cfif>>
				<span class="k-form-hint">Removes every comment by this commenter.</span>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="subscribe">Subscribed:</label></td>
			<td class="#blockClass#">
				<cfsilent>
				<!--- This field may not be defined (it may be null in the database) --->
				<cfscript>
					if (structKeyExists(getComment[1], "Subscribe" )) {
						subscribe = getComment[1]["Subscribe"];
					} else {
						subscribe = 0;
					}
				</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="subscribe" name="subscribe" type="checkbox" <cfif subscribe>checked</cfif>>
				<span class="k-form-hint">Emailed when new comments are posted.</span>
			</td>
		  </tr>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#" align="right"><label for="moderated">Moderated:</label></td>
			<td class="#blockClass#">
				<cfsilent>
				<!--- This field may not be defined (it may be null in the database) --->
				<cfscript>
					if (structKeyExists(getComment[1], "Moderated" )) {
						moderated = getComment[1]["Moderated"];
					} else {
						moderated = 0;
					}
				</cfscript>
				</cfsilent>
				<input class="k-checkbox" id="moderated" name="moderated" type="checkbox" <cfif moderated>checked</cfif>>
			</td>
		  </tr>

		  <tr class="blockSpacer"><td colspan="2" class="#blockClass#"></td></tr>
		  <cfset blockClass = HtmlUtilsObj.getKendoClass(blockClass)>
		  <tr class="blockSpacer"><td colspan="2" class="border #blockClass#"></td></tr>
		  <tr>
			<td class="#blockClass#"></td>
			<td class="#blockClass#">
				<button id="commentDetailSubmit" class="k-button k-primary" type="button">Submit</button>
				<!--- Reply (2026-11-07): answer this comment in its own window (126). --->
				<button class="k-button" type="button" onclick="createAdminInterfaceWindow(126, <cfoutput>#val(URL.optArgs)#</cfoutput>);">Reply</button>
				<!--- The comment itself, on its post (2026-12-21, owner). --->
				<cfif len(commentShownLink)><a class="k-button" href="#encodeForHtmlAttribute(commentShownLink)#" target="_blank" rel="noopener" title="See this comment on its post, in a new tab"><i class="fas fa-external-link-alt" style="margin-right: 7px"></i>Open on the post</a><cfelse><span class="k-form-hint">Not showing on the post: it isn't approved, or its post isn't showing it.</span></cfif>
			</td>
		  </tr>
		</table>
		</cfoutput>
	</cfif>
	</form>
					
	<script>
		$(document).ready(function() {
		
			// !!! Note on the validators, all forms need a name attribute, otherwise the positioning of the messages will not work. --->
			var commentDetailFormValidator = $("#commentDetails").kendoValidator({
				<!--- Set up custom validation rules --->
				rules: {
					<!--- Commenter --->
					commenterRequired:
					function(input){
						if (input.is("[id='commenter']") && $.trim(input.val()).length < 7){
							<!--- Display an error on the page. --->
							input.attr("data-commenterRequired-msg", "The commenter field must be at least 7 characters");
							<!--- Focus on the current element --->
							$( "#commenter" ).focus();
							return false;
						}                                    
						return true;
					},
					commenterIsNumeric:
					function(input){
						if (input.is("[id='commenter']") && $.isNumeric(input.val())){
							<!--- Display an error on the page. --->
							input.attr("data-commenterIsNumeric-msg", "The commenter may not be numeric");
							<!--- Focus on the current element --->
							$( "#commenter" ).focus();
							return false;
						}                                    
						return true;
					},
					<!--- Email --->
					commenterEmailRequired:
					function(input){
						if (input.is("[id='commenterEmail']") && $.trim(input.val()).length == ''){
							<!--- Display an error on the page. --->
							input.attr("data-commenterEmailRequired-msg", "Required.");
							<!--- Focus on the current element --->
							$( "#commenterEmail" ).focus();
							return false;
						}                                    
						return true;
					}
				}
			}).data("kendoValidator");
		
			<!--- Invoked when the submit button is clicked. Instead of using '$("form").submit(function(event) {' and 'event.preventDefault();', we are using direct binding here to speed up the event. --->
			var commentDetailSubmit = $('#commentDetailSubmit');
			commentDetailSubmit.on('click', function(e){      
                e.preventDefault();         
				if (commentDetailFormValidator.validate()) {
					
					if ( ($('#spam').is(':checked')) ) {
						<!--- Raise a warning if the user chose to remove or make something as spam Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension. --->
						$.when(kendo.ui.ExtYesNoDialog.show({ 
							title: "Mark as spam?",
							message: "Are you sure? This will remove every comment by this user and mark the IP address as spam.",
							icon: "k-ext-warning",
							width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
							height: "215px"
						})
						).done(function (response) { // If the user clicked 'yes', post it.
							if (response['button'] == 'Yes'){// remember that js is case sensitive.
								<!--- Post it --->
								postCommentDetails('update');
							}//..if (response['button'] == 'Yes'){
						});
					} else if ( ($('#remove').is(':checked')) ) {
						<!--- Raise a warning if the user chose to remove or make something as spam Note: this is a custom library that I am using. The ExtAlertDialog is not a part of Kendo but an extension. --->
						$.when(kendo.ui.ExtYesNoDialog.show({ 
							title: "Remove post?",
							message: "Are you sure? This will delete this comment.",
							icon: "k-ext-warning",
							width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", 
							height: "215px"
						})
						).done(function (response) { // If the user clicked 'yes', post it.
							if (response['button'] == 'Yes'){// remember that js is case sensitive.
								<!--- Post it --->
								postCommentDetails('update');
							}//..if (response['button'] == 'Yes'){
						});
					} else {//..if ( ($('#spam').is(':checked')) || ($('#remove').is(':checked')) ){
						<!--- submit the form. Note: when testing the ui validator, comment out the post line below. It will only validate and not actually do anything when you post. alert('posting'); --->
						postCommentDetails('update');
					}
				} else {
					$.when(kendo.ui.ExtAlertDialog.show({ title: "There are errors", message: "Required fields have not been filled out. Please correct the highlighted fields and try again", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>", icon: "k-ext-warning" }) // or k-ext-error, k-ext-question
						).done(function () {
						<!--- Do nothing --->
					});


				}
			});
		});//...document.ready
		
		<!--- Post method on the detail form called from the commentDetailFormValidator method on the detail page. The action variable will either be 'update' or 'insert'. --->
		function postCommentDetails(action){
			<!--- Open up a please wait dialog --->
			$.when(kendo.ui.ExtWaitDialog.show({ title: "Please wait...", message: "Please wait while we process the comment.", icon: "k-ext-information" }));
			
			jQuery.ajax({
				type: 'post', 
				url: '<cfoutput>#application.baseUrl#</cfoutput>/api/Comments.cfc?method=saveComment',
				data: { // arguments
					<!--- We are going to map the extact same arguments, in order, of the method in the cfc here. Notes: we can also use 'data: $("#deptDetails").serialize()' or use the stringify method to pass it as an array of values. --->
					csrfToken: '<cfoutput>#csrfToken#</cfoutput>',
					action: action, // either update or insert.
					commentId: $("#commentId").val(),
					<!--- No postId (2026-12-07): saveComment has no postId argument, and since the 2025 ColdFusion updates Adobe ColdFusion refuses
					a remote call that sends an argument the function does not have ("Function saveComment does not support postid as an argument"),
					so every Save in this window failed on gregoryalexander.com. --->
					commenter: $("#commenter").val(),
					commenterEmail: $("#commenterEmail").val(),
					commenterWebsite:  $("#commenterWebsite").val(),
					commenterIp: '<cfoutput>#cgi.remote_addr#</cfoutput>',
					commenterHttpUserAgent: '<cfoutput>#cgi.http_user_agent#</cfoutput>',
					<!--- Get the contents of the editor --->
					comment: tinymce.get("<cfoutput>#selectorName#</cfoutput>").getContent(),
					<!--- Get the value of the checkboxes --->
					approved: $('#approved').is(':checked'), // checkbox boolean value.
					remove: $('#remove').is(':checked'), // checkbox boolean value.
					spam: $('#spam').is(':checked'), // checkbox boolean value.
					subscribe: $('#subscribe').is(':checked'), // checkbox boolean value.
					moderated: $('#moderated').is(':checked') // checkbox boolean value.
				},
				dataType: "json",
				success: commentUpdateResult, // calls the result function.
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
					$.when(kendo.ui.ExtAlertDialog.show({ title: "Error while consuming the saveComment function", message: error, icon: "k-ext-error", width: "<cfoutput>#application.kendoExtendedUiWindowWidth#</cfoutput>" }) // or k-ext-error, k-ext-information, k-ext-question, k-ext-warning.  You can also specify height.
						).done(function () {
						<!--- Do nothing --->
					});
				}//...if (jqXHR.status === 403) { 
			});//...jQuery.ajax({
		};
		
		function commentUpdateResult(response){
			<!--- Close the wait window that was launched in the calling function. --->
			kendo.ui.ExtWaitDialog.hide();
			// Refresh the <cfif application.kendoCommercial>kendo<cfelse>jsgrid</cfif> grid 
		<cfif application.kendoCommercial and 1 eq 2><!---We are not using the Kendo grids right now.--->
			$('#commentsGrid').data('kendoGrid').dataSource.read();
		<cfelse>
			<!--- Refresh the entire comments window --->
			$("#recentCommentsGridWindow").data("kendoWindow").refresh();
		</cfif>
			<!--- Close the detail window --->
			jQuery('#commentDetailWindow').kendoWindow('destroy');
		}
	</script>